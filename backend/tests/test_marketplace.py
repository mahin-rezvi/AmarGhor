from datetime import datetime, timedelta, timezone

import pytest
from pydantic import ValidationError
from sqlalchemy.exc import IntegrityError

from app.models import CompanyProfile, Listing, User, user_roles
from app.config import settings
from app.routers import auth as auth_router
from app.schemas import ListingUpdate
from app.security import hash_password


def make_account(db, *, name, phone, role):
    user = User(
        full_name=name,
        phone=phone,
        password_hash=hash_password("correct horse battery staple"),
        role=role,
    )
    db.add(user)
    db.flush()
    db.execute(user_roles.insert().values(user_id=user.id, role=role))
    db.commit()
    return user


def bearer(response):
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def test_registration_refresh_rotation_and_logout(client):
    registered = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Test Tenant",
            "phone": "01712345678",
            "email": "tenant@example.com",
            "password": "correct horse battery staple",
            "role": "tenant",
        },
    )
    assert registered.status_code == 201
    first = registered.json()
    assert first["user"]["phone"] == "+8801712345678"
    assert "admin" not in first["user"]["roles"]

    profile = client.get("/api/v1/auth/me", headers=bearer(registered))
    assert profile.status_code == 200
    assert profile.json()["full_name"] == "Test Tenant"

    rotated = client.post("/api/v1/auth/refresh", json={"refresh_token": first["refresh_token"]})
    assert rotated.status_code == 200
    assert rotated.json()["refresh_token"] != first["refresh_token"]
    assert client.post(
        "/api/v1/auth/refresh", json={"refresh_token": first["refresh_token"]}
    ).status_code == 401
    assert client.get("/api/v1/auth/me", headers=bearer(rotated)).status_code == 401


def test_google_auth_requires_phone_for_new_users_and_reuses_linked_identity(
    client, test_sessions, monkeypatch
):
    monkeypatch.setattr(settings, "google_oauth_client_id", "web-client-id")
    monkeypatch.setattr(
        auth_router,
        "_verify_google_id_token",
        lambda _: {
            "sub": "google-user-123",
            "email": "google@example.com",
            "email_verified": True,
            "name": "Google User",
            "picture": "https://example.com/avatar.png",
        },
    )
    payload = {"id_token": "a-valid-test-google-id-token", "role": "landlord"}

    needs_phone = client.post("/api/v1/auth/google", json=payload)
    assert needs_phone.status_code == 428
    assert needs_phone.json()["detail"]["code"] == "phone_required"

    registered = client.post(
        "/api/v1/auth/google", json={**payload, "phone": "01712345678"}
    )
    assert registered.status_code == 200, registered.text
    result = registered.json()
    assert result["user"]["phone"] == "+8801712345678"
    assert result["user"]["email_verified"] is True
    assert result["user"]["roles"] == ["landlord"]

    logged_in = client.post("/api/v1/auth/google", json={"id_token": payload["id_token"]})
    assert logged_in.status_code == 200, logged_in.text
    assert logged_in.json()["user"]["id"] == result["user"]["id"]
    assert test_sessions.query(User).filter_by(google_sub="google-user-123").count() == 1


def test_google_auth_links_an_existing_account_by_verified_email(
    client, test_sessions, monkeypatch
):
    user = User(
        full_name="Existing Account",
        phone="+8801712345679",
        email="google@example.com",
        password_hash=hash_password("correct horse battery staple"),
        role="tenant",
    )
    test_sessions.add(user)
    test_sessions.flush()
    test_sessions.execute(user_roles.insert().values(user_id=user.id, role="tenant"))
    test_sessions.commit()
    user_id = user.id

    monkeypatch.setattr(settings, "google_oauth_client_id", "web-client-id")
    monkeypatch.setattr(
        auth_router,
        "_verify_google_id_token",
        lambda _: {
            "sub": "google-user-existing",
            "email": "google@example.com",
            "email_verified": True,
            "name": "Google User",
        },
    )
    response = client.post(
        "/api/v1/auth/google",
        json={"id_token": "a-valid-test-google-id-token"},
    )

    assert response.status_code == 200, response.text
    assert response.json()["user"]["id"] == user_id
    test_sessions.refresh(user)
    assert test_sessions.get(User, user_id).google_sub == "google-user-existing"


def test_google_auth_rejects_unverified_email(client, monkeypatch):
    monkeypatch.setattr(settings, "google_oauth_client_id", "web-client-id")
    monkeypatch.setattr(
        auth_router,
        "_verify_google_id_token",
        lambda _: {
            "sub": "google-user-456",
            "email": "unverified@example.com",
            "email_verified": False,
        },
    )
    response = client.post(
        "/api/v1/auth/google",
        json={"id_token": "another-valid-test-google-id-token"},
    )
    assert response.status_code == 401


def test_owner_and_company_profiles_are_role_scoped_and_persisted(
    client, test_sessions
):
    landlord = make_account(
        test_sessions, name="Owner", phone="+8801712345680", role="landlord"
    )
    agent = make_account(
        test_sessions, name="Agency", phone="+8801712345681", role="agent"
    )
    tenant = make_account(
        test_sessions, name="Tenant", phone="+8801712345682", role="tenant"
    )
    landlord_login = client.post(
        "/api/v1/auth/login",
        json={"identifier": landlord.phone, "password": "correct horse battery staple"},
    )
    agent_login = client.post(
        "/api/v1/auth/login",
        json={"identifier": agent.phone, "password": "correct horse battery staple"},
    )
    tenant_login = client.post(
        "/api/v1/auth/login",
        json={"identifier": tenant.phone, "password": "correct horse battery staple"},
    )
    assert client.get(
        "/api/v1/profiles/owner", headers=bearer(landlord_login)
    ).status_code == 200
    empty_company = client.get(
        "/api/v1/profiles/company", headers=bearer(agent_login)
    )
    assert empty_company.status_code == 200
    assert empty_company.json()["business_name"] == ""

    owner_profile = {
        "about": "Family-owned rental homes in Dhaka.",
        "public_phone": "+8801712345683",
        "public_email": "owner@example.com",
        "whatsapp": "+8801712345683",
        "public_address": "Mirpur, Dhaka",
        "city": "Dhaka",
        "website": "https://owner.example.com",
        "preferred_contact": "whatsapp",
    }
    saved_owner = client.put(
        "/api/v1/profiles/owner",
        headers=bearer(landlord_login),
        json=owner_profile,
    )
    assert saved_owner.status_code == 200, saved_owner.text
    assert saved_owner.json()["preferred_contact"] == "whatsapp"
    assert client.get(
        "/api/v1/profiles/owner", headers=bearer(landlord_login)
    ).json()["public_email"] == "owner@example.com"

    company_profile = {
        "business_name": "Amar Homes",
        "legal_name": "Amar Homes Limited",
        "registration_number": "RJSC-001",
        "contact_name": "Company Contact",
        "public_phone": "+8801712345684",
        "public_email": "hello@amarhomes.example",
        "website": "https://amarhomes.example",
        "office_address": "Gulshan, Dhaka",
        "city": "Dhaka",
        "service_areas": ["Dhaka", "Chattogram", "Dhaka"],
        "description": "Residential property management.",
        "logo_url": "https://amarhomes.example/logo.png",
        "founded_year": 2018,
    }
    saved_company = client.put(
        "/api/v1/profiles/company",
        headers=bearer(agent_login),
        json=company_profile,
    )
    assert saved_company.status_code == 200, saved_company.text
    assert saved_company.json()["service_areas"] == ["Dhaka", "Chattogram"]
    assert client.get(
        "/api/v1/profiles/company", headers=bearer(agent_login)
    ).json()["business_name"] == "Amar Homes"
    assert client.get(
        "/api/v1/profiles/company", headers=bearer(tenant_login)
    ).status_code == 403


def test_public_company_directory_filters_and_shows_only_available_listings(
    client, test_sessions
):
    agent = make_account(
        test_sessions, name="Agency Owner", phone="+8801712345701", role="agent"
    )
    test_sessions.add(
        CompanyProfile(
            user_id=agent.id,
            business_name="Dhaka Home Partners",
            legal_name="Dhaka Home Partners Limited",
            registration_number="PRIVATE-REG-1",
            contact_name="Private Contact",
            city="Dhaka",
            service_areas=["Dhaka", "Chattogram"],
            description="Residential rentals across Bangladesh.",
            public_phone="+8801712345702",
        )
    )
    test_sessions.add(
        Listing(
            owner_id=agent.id,
            title="Company apartment in Dhanmondi",
            description="A reviewed rental apartment available now.",
            division="Dhaka",
            district="Dhaka",
            city="Dhaka",
            thana="Dhanmondi",
            area="Dhanmondi",
            category="Family",
            property_type="Apartment",
            rent_bdt=30000,
            bedrooms=2,
            bathrooms=2,
            floor_area_sqft=1000,
            status="approved",
            is_available=True,
        )
    )
    test_sessions.add(
        Listing(
            owner_id=agent.id,
            title="Pending company apartment",
            description="This property is not yet available publicly.",
            division="Dhaka",
            district="Dhaka",
            city="Dhaka",
            thana="Dhanmondi",
            area="Dhanmondi",
            category="Family",
            property_type="Apartment",
            rent_bdt=28000,
            bedrooms=2,
            bathrooms=1,
            floor_area_sqft=900,
            status="pending",
            is_available=True,
        )
    )
    test_sessions.commit()

    directory = client.get(
        "/api/v1/companies", params={"q": "Chattogram", "city": "Dhaka"}
    )
    assert directory.status_code == 200, directory.text
    result = directory.json()
    assert result["total"] == 1
    company = result["items"][0]
    assert company["business_name"] == "Dhaka Home Partners"
    assert company["active_listing_count"] == 1
    assert company["public_phone"] == "+8801712345702"
    assert "registration_number" not in company
    assert "legal_name" not in company
    assert "contact_name" not in company

    detail = client.get(f"/api/v1/companies/{agent.id}")
    assert detail.status_code == 200
    assert detail.json()["active_listing_count"] == 1
    assert client.get(
        "/api/v1/listings", params={"owner_id": agent.id}
    ).json()["total"] == 1
    assert client.get("/api/v1/companies/999999").status_code == 404


def test_search_moderation_filters_favorites_and_reports(client, test_sessions):
    landlord = make_account(test_sessions, name="Landlord", phone="+8801712345601", role="landlord")
    tenant = make_account(test_sessions, name="Tenant", phone="+8801712345602", role="tenant")
    admin = make_account(test_sessions, name="Admin", phone="+8801712345603", role="admin")

    landlord_login = client.post(
        "/api/v1/auth/login",
        json={"identifier": landlord.phone, "password": "correct horse battery staple"},
    )
    tenant_login = client.post(
        "/api/v1/auth/login",
        json={"identifier": tenant.phone, "password": "correct horse battery staple"},
    )
    admin_login = client.post(
        "/api/v1/auth/login",
        json={"identifier": admin.phone, "password": "correct horse battery staple"},
    )
    assert landlord_login.status_code == tenant_login.status_code == admin_login.status_code == 200

    created = client.post(
        "/api/v1/listings",
        headers=bearer(landlord_login),
        json={
            "title": "Bright family apartment in Mirpur",
            "description": "A bright and airy home with lift, security and parking.",
            "division": "Dhaka",
            "district": "Dhaka",
            "city": "Dhaka",
            "thana": "Pallabi",
            "area": "Mirpur 12",
            "neighborhood": "Pallabi",
            "rent_bdt": 24000,
            "deposit_bdt": None,
            "bedrooms": 3,
            "bathrooms": 2,
            "floor_area_sqft": 1250,
            "category": "Family",
            "facilities": ["Lift", "Parking", "Security"],
        },
    )
    assert created.status_code == 201, created.text
    listing_id = created.json()["id"]
    assert created.json()["deposit_bdt"] is None
    assert client.get("/api/v1/listings").json()["total"] == 0

    approved = client.patch(
        f"/api/v1/listings/{listing_id}/moderation",
        headers=bearer(admin_login),
        json={"status": "approved"},
    )
    assert approved.status_code == 200
    assert approved.json()["verified"] is True

    search = client.get(
        "/api/v1/listings",
        params={"q": "Pallabi", "min_rent": 20000, "max_rent": 25000, "min_bedrooms": 3, "facility": ["Parking"], "page": 1, "page_size": 1},
    )
    assert search.status_code == 200
    assert search.json()["total"] == 1
    assert search.json()["items"][0]["id"] == listing_id

    favorite = client.put(f"/api/v1/listings/{listing_id}/favorite", headers=bearer(tenant_login))
    assert favorite.status_code == 204
    assert [item["id"] for item in client.get("/api/v1/listings/me/favorites", headers=bearer(tenant_login)).json()] == [listing_id]

    report = client.post(
        f"/api/v1/listings/{listing_id}/report",
        headers=bearer(tenant_login),
        json={"reason": "incorrect_information", "details": "Please verify the listed rent."},
    )
    assert report.status_code == 201
    pending_reports = client.get("/api/v1/listings/admin/reports", headers=bearer(admin_login))
    assert pending_reports.status_code == 200
    assert pending_reports.json()[0]["id"] == report.json()["id"]

    assert client.delete(
        f"/api/v1/listings/{listing_id}", headers=bearer(landlord_login)
    ).status_code == 204
    assert client.patch(
        f"/api/v1/listings/{listing_id}/availability",
        headers=bearer(landlord_login),
        params={"available": True},
    ).status_code == 409


def test_messaging_visits_preferences_and_notifications(client, test_sessions):
    landlord = make_account(test_sessions, name="Landlord", phone="+8801712345611", role="landlord")
    tenant = make_account(test_sessions, name="Tenant", phone="+8801712345612", role="tenant")
    admin = make_account(test_sessions, name="Admin", phone="+8801712345613", role="admin")
    logins = {
        role: client.post(
            "/api/v1/auth/login",
            json={"identifier": user.phone, "password": "correct horse battery staple"},
        )
        for role, user in (("landlord", landlord), ("tenant", tenant), ("admin", admin))
    }
    listing = Listing(
        owner_id=landlord.id,
        title="Home near Dhanmondi lake",
        description="A good family apartment close to shops and transport.",
        division="Dhaka",
        district="Dhaka",
        city="Dhaka",
        thana="Dhanmondi",
        area="Dhanmondi",
        category="Family",
        property_type="Apartment",
        rent_bdt=32000,
        bedrooms=2,
        bathrooms=2,
        floor_area_sqft=1050,
        facilities="Lift, Balcony",
        status="approved",
        is_available=True,
    )
    test_sessions.add(listing)
    test_sessions.commit()

    preference = client.put(
        "/api/v1/listings/me/preferences",
        headers=bearer(logins["tenant"]),
        json={"city": "Dhaka", "category": "Family", "max_rent": 40000},
    )
    assert preference.status_code == 200
    assert client.get("/api/v1/listings/recommendations", headers=bearer(logins["tenant"])).json()["total"] == 1

    conversation = client.post(
        "/api/v1/conversations",
        headers=bearer(logins["tenant"]),
        json={"listing_id": listing.id, "first_message": "Is this home still available?"},
    )
    assert conversation.status_code == 201
    conversation_id = conversation.json()["id"]
    message = client.post(
        f"/api/v1/conversations/{conversation_id}/messages",
        headers=bearer(logins["landlord"]),
        json={"body": "Yes, it is available."},
    )
    assert message.status_code == 201
    messages = client.get(
        f"/api/v1/conversations/{conversation_id}/messages",
        headers=bearer(logins["tenant"]),
    )
    assert messages.status_code == 200
    assert len(messages.json()) == 2

    visit = client.post(
        "/api/v1/appointments",
        headers=bearer(logins["tenant"]),
        json={
            "listing_id": listing.id,
            "visit_at": (datetime.now(timezone.utc) + timedelta(days=2)).isoformat(),
            "note": "Evening visit preferred.",
        },
    )
    assert visit.status_code == 201
    confirmed = client.patch(
        f"/api/v1/appointments/{visit.json()['id']}",
        headers=bearer(logins["landlord"]),
        json={"status": "confirmed"},
    )
    assert confirmed.status_code == 200
    assert confirmed.json()["status"] == "confirmed"

    cancelled = client.patch(
        f"/api/v1/appointments/{visit.json()['id']}",
        headers=bearer(logins["tenant"]),
        json={"status": "cancelled"},
    )
    assert cancelled.status_code == 200
    assert cancelled.json()["status"] == "cancelled"
    assert client.patch(
        f"/api/v1/appointments/{visit.json()['id']}",
        headers=bearer(logins["landlord"]),
        json={"status": "confirmed"},
    ).status_code == 409

    notifications = client.get("/api/v1/notifications/unread-count", headers=bearer(logins["tenant"]))
    assert notifications.status_code == 200
    assert notifications.json()["count"] >= 1


def test_listing_constraints_and_coordinate_validation(client, test_sessions):
    landlord = make_account(test_sessions, name="Landlord", phone="+8801712345691", role="landlord")
    invalid_listing = Listing(
        owner_id=landlord.id,
        title="Invalid rent test",
        description="A sufficiently long property description for a test.",
        division="Dhaka",
        district="Dhaka",
        city="Dhaka",
        thana="",
        area="Mirpur",
        category="Family",
        property_type="Apartment",
        rent_bdt=-1,
        bedrooms=2,
        bathrooms=1,
        floor_area_sqft=800,
    )
    test_sessions.add(invalid_listing)
    with pytest.raises(IntegrityError):
        test_sessions.commit()
    test_sessions.rollback()

    with pytest.raises(ValidationError, match="Latitude and longitude"):
        ListingUpdate(latitude=23.8)
    with pytest.raises(ValidationError, match="Latitude and longitude"):
        ListingUpdate(latitude=None)


def test_role_addition_phone_otp_and_password_reset(client, monkeypatch):
    monkeypatch.setattr(settings, "dev_otp_mode", True)
    monkeypatch.setattr(settings, "app_env", "development")
    registered = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Account Owner",
            "phone": "01812345678",
            "password": "starting password 123",
            "role": "tenant",
        },
    )
    assert registered.status_code == 201
    headers = bearer(registered)

    added_role = client.post("/api/v1/auth/roles", headers=headers, json={"role": "landlord"})
    assert added_role.status_code == 200
    assert set(added_role.json()["roles"]) == {"tenant", "landlord"}
    assert added_role.json()["role"] == "landlord"
    assert client.post("/api/v1/auth/active-role", headers=headers, json={"role": "tenant"}).status_code == 200

    sent = client.post("/api/v1/auth/otp/send", headers=headers, json={"phone": "01812345678", "purpose": "phone_verification"})
    assert sent.status_code == 200
    assert sent.json()["development_mode"] is True
    verified = client.post("/api/v1/auth/otp/verify-phone", headers=headers, json={"phone": "01812345678", "purpose": "phone_verification", "code": sent.json()["development_code"]})
    assert verified.status_code == 200
    assert verified.json()["phone_verified"] is True

    reset_code = client.post("/api/v1/auth/password/forgot", json={"phone": "01812345678", "purpose": "password_reset"})
    assert reset_code.status_code == 200
    assert reset_code.json()["development_mode"] is True
    reset = client.post("/api/v1/auth/password/reset", json={"phone": "01812345678", "purpose": "password_reset", "code": reset_code.json()["development_code"], "new_password": "replacement password 456"})
    assert reset.status_code == 204
    login = client.post("/api/v1/auth/login", json={"identifier": "01812345678", "password": "replacement password 456"})
    assert login.status_code == 200
