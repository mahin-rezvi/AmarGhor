from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response, status
from sqlalchemy import case, delete, func, or_, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.dependencies import admin_user, current_user, optional_user
from app.models import (
    AuthSession,
    Listing,
    ListingAgent,
    ListingMedia,
    ListingReport,
    Notification,
    RecentlyViewed,
    TenantPreference,
    User,
    VisitAppointment,
    favorites,
    user_roles,
    utcnow,
)
from app.schemas import (
    AssignAgentInput,
    DashboardStats,
    ListingCreate,
    ListingOut,
    ListingPage,
    ListingUpdate,
    ModerationInput,
    ListingReportCreate,
    ListingReportOut,
    ListingReportUpdate,
    MediaLinkInput,
    PreferenceUpdate,
    UserOut,
)
from app.services.notifications import create_notification
from app.services.rate_limit import enforce_limit
from app.services.storage import verify_uploaded_object

router = APIRouter(prefix="/listings", tags=["properties"])


def _has_role(db: Session, user: User, role: str) -> bool:
    return bool(db.scalar(select(user_roles.c.user_id).where(user_roles.c.user_id == user.id, user_roles.c.role == role)))


def _payload(item: Listing) -> dict:
    return {
        "id": item.id,
        "owner_id": item.owner_id,
        "owner_name": item.owner.full_name if item.owner else "",
        "owner_verified": bool(item.owner and item.owner.identity_verified),
        "title": item.title,
        "description": item.description,
        "division": item.division,
        "district": item.district,
        "city": item.city,
        "thana": item.thana,
        "area": item.area,
        "neighborhood": item.neighborhood,
        "public_address": item.public_address,
        "latitude": item.latitude,
        "longitude": item.longitude,
        "property_type": item.property_type,
        "category": item.category,
        "rent_bdt": item.rent_bdt,
        "advance_bdt": item.advance_bdt,
        "deposit_bdt": item.deposit_bdt,
        "service_charge_bdt": item.service_charge_bdt,
        "electricity_charge_bdt": item.electricity_charge_bdt,
        "gas_charge_bdt": item.gas_charge_bdt,
        "water_charge_bdt": item.water_charge_bdt,
        "other_charges_bdt": item.other_charges_bdt,
        "bedrooms": item.bedrooms,
        "bathrooms": item.bathrooms,
        "floor_area_sqft": item.floor_area_sqft,
        "floor_number": item.floor_number,
        "balconies": item.balconies,
        "furnishing": item.furnishing,
        "facilities": item.facilities_list,
        "images": ([media.url for media in sorted(item.media, key=lambda m: (not m.is_cover, m.position)) if media.media_type == "image"]
                   or [url for url in item.image_urls.split("\n") if url]),
        "videos": [media.url for media in item.media if media.media_type == "video"],
        "available_from": item.available_from,
        "is_available": item.is_available,
        "verified": item.verified,
        "featured": item.featured,
        "status": item.status,
        "moderation_note": item.moderation_note,
        "views": item.views,
        "created_at": item.created_at,
        "updated_at": item.updated_at,
    }


def _can_manage(db: Session, item: Listing, user: User) -> bool:
    if item.owner_id == user.id and (_has_role(db, user, "landlord") or _has_role(db, user, "agent")):
        return True
    return bool(
        _has_role(db, user, "agent")
        and db.scalar(select(ListingAgent.listing_id).where(ListingAgent.listing_id == item.id, ListingAgent.agent_id == user.id))
    )


def _get_listing(db: Session, listing_id: int, *, for_update: bool = False) -> Listing:
    statement = select(Listing).where(Listing.id == listing_id)
    if for_update:
        statement = statement.with_for_update()
    item = db.scalar(statement)
    if not item:
        raise HTTPException(status_code=404, detail="Property not found")
    return item


def _search_stmt(
    *, q: str | None, division: str | None, district: str | None, city: str | None,
    thana: str | None, area: str | None, neighborhood: str | None,
    min_rent: int | None, max_rent: int | None, min_bedrooms: int | None,
    max_bedrooms: int | None, bathrooms: int | None,
    min_area_sqft: int | None, max_area_sqft: int | None,
    category: str | None, property_type: str | None, furnishing: str | None,
    facilities: list[str], available_now: bool, available_from: date | None,
    owner_id: int | None = None,
):
    stmt = select(Listing).where(Listing.status == "approved", Listing.is_available.is_(True))
    if owner_id is not None:
        stmt = stmt.where(Listing.owner_id == owner_id)
    if q and q.strip():
        words = [word for word in q.strip().split() if word]
        for word in words:
            pattern = f"%{word}%"
            stmt = stmt.where(or_(
                Listing.title.ilike(pattern), Listing.description.ilike(pattern), Listing.area.ilike(pattern),
                Listing.neighborhood.ilike(pattern), Listing.thana.ilike(pattern), Listing.city.ilike(pattern),
                Listing.district.ilike(pattern), Listing.division.ilike(pattern),
            ))
    for column, value in (
        (Listing.division, division), (Listing.district, district), (Listing.city, city),
        (Listing.thana, thana), (Listing.area, area), (Listing.neighborhood, neighborhood),
        (Listing.category, category), (Listing.property_type, property_type), (Listing.furnishing, furnishing),
    ):
        if value:
            stmt = stmt.where(column.ilike(f"%{value.strip()}%"))
    if min_rent is not None:
        stmt = stmt.where(Listing.rent_bdt >= min_rent)
    if max_rent is not None:
        stmt = stmt.where(Listing.rent_bdt <= max_rent)
    if min_bedrooms is not None:
        stmt = stmt.where(Listing.bedrooms >= min_bedrooms)
    if max_bedrooms is not None:
        stmt = stmt.where(Listing.bedrooms <= max_bedrooms)
    if bathrooms is not None:
        stmt = stmt.where(Listing.bathrooms >= bathrooms)
    if min_area_sqft is not None:
        stmt = stmt.where(Listing.floor_area_sqft >= min_area_sqft)
    if max_area_sqft is not None:
        stmt = stmt.where(Listing.floor_area_sqft <= max_area_sqft)
    for facility in facilities:
        normalized = facility.strip()
        if normalized:
            stmt = stmt.where(Listing.facilities.ilike(f"%{normalized}%"))
    if available_now:
        stmt = stmt.where(or_(Listing.available_from.is_(None), Listing.available_from <= date.today()))
    elif available_from:
        stmt = stmt.where(or_(Listing.available_from.is_(None), Listing.available_from <= available_from))
    return stmt


def _page_results(db: Session, stmt, *, q: str | None, sort: str, page: int, page_size: int) -> ListingPage:
    total = db.scalar(select(func.count()).select_from(stmt.order_by(None).subquery())) or 0
    if sort == "price_asc":
        ordering = [Listing.rent_bdt.asc(), Listing.id.desc()]
    elif sort == "price_desc":
        ordering = [Listing.rent_bdt.desc(), Listing.id.desc()]
    elif sort == "most_viewed":
        ordering = [Listing.views.desc(), Listing.id.desc()]
    elif sort == "relevant":
        if q:
            pattern = f"%{q.strip()}%"
            relevance = case(
                (Listing.title.ilike(q.strip()), 0),
                (Listing.title.ilike(pattern), 1),
                (Listing.area.ilike(pattern), 2),
                (Listing.featured.is_(True), 3),
                else_=4,
            )
            ordering = [relevance.asc(), Listing.created_at.desc()]
        else:
            ordering = [Listing.featured.desc(), Listing.verified.desc(), Listing.created_at.desc()]
    else:
        ordering = [Listing.created_at.desc(), Listing.id.desc()]
    items = db.scalars(stmt.order_by(*ordering).offset((page - 1) * page_size).limit(page_size)).all()
    return ListingPage(items=[_payload(item) for item in items], total=total, page=page, page_size=page_size)


@router.get("", response_model=ListingPage)
def search_listings(
    q: str | None = None, division: str | None = None, district: str | None = None,
    city: str | None = None, thana: str | None = None, area: str | None = None,
    neighborhood: str | None = None,
    min_rent: int | None = Query(default=None, ge=0), max_rent: int | None = Query(default=None, ge=0),
    min_bedrooms: int | None = Query(default=None, ge=0), max_bedrooms: int | None = Query(default=None, ge=0),
    bathrooms: int | None = Query(default=None, ge=0),
    min_area_sqft: int | None = Query(default=None, ge=0), max_area_sqft: int | None = Query(default=None, ge=0),
    category: str | None = None, property_type: str | None = None, furnishing: str | None = None,
    facility: list[str] = Query(default=[]), available_now: bool = False, available_from: date | None = None,
    sort: str = Query(default="newest", pattern="^(newest|price_asc|price_desc|most_viewed|relevant)$"),
    owner_id: int | None = Query(default=None, ge=1),
    page: int = Query(default=1, ge=1), page_size: int = Query(default=12, ge=1, le=48),
    db: Session = Depends(get_db),
):
    if min_rent is not None and max_rent is not None and min_rent > max_rent:
        raise HTTPException(status_code=422, detail="Minimum rent must not exceed maximum rent")
    if min_bedrooms is not None and max_bedrooms is not None and min_bedrooms > max_bedrooms:
        raise HTTPException(status_code=422, detail="Minimum bedrooms must not exceed maximum bedrooms")
    if min_area_sqft is not None and max_area_sqft is not None and min_area_sqft > max_area_sqft:
        raise HTTPException(status_code=422, detail="Minimum area must not exceed maximum area")
    stmt = _search_stmt(
        q=q, division=division, district=district, city=city, thana=thana, area=area, neighborhood=neighborhood,
        min_rent=min_rent, max_rent=max_rent, min_bedrooms=min_bedrooms, max_bedrooms=max_bedrooms,
        bathrooms=bathrooms, min_area_sqft=min_area_sqft, max_area_sqft=max_area_sqft,
        category=category, property_type=property_type, furnishing=furnishing, facilities=facility,
        available_now=available_now, available_from=available_from, owner_id=owner_id,
    )
    return _page_results(db, stmt, q=q, sort=sort, page=page, page_size=page_size)


@router.get("/featured", response_model=list[ListingOut])
def featured(db: Session = Depends(get_db)):
    items = db.scalars(
        select(Listing).where(
            Listing.status == "approved", Listing.is_available.is_(True), Listing.featured.is_(True)
        ).order_by(Listing.created_at.desc()).limit(8)
    ).all()
    return [_payload(item) for item in items]


@router.get("/popular-locations")
def popular_locations(db: Session = Depends(get_db)):
    rows = db.execute(
        select(Listing.city, Listing.area, func.count(Listing.id).label("listing_count"))
        .where(Listing.status == "approved", Listing.is_available.is_(True))
        .group_by(Listing.city, Listing.area)
        .order_by(func.count(Listing.id).desc(), Listing.area.asc())
        .limit(12)
    ).all()
    return [{"city": row.city, "area": row.area, "listing_count": row.listing_count} for row in rows]


@router.get("/mine", response_model=list[ListingOut])
def my_listings(db: Session = Depends(get_db), user: User = Depends(current_user)):
    if not (_has_role(db, user, "landlord") or _has_role(db, user, "agent")):
        raise HTTPException(status_code=403, detail="A landlord or agent role is required")
    owned = select(Listing.id).where(Listing.owner_id == user.id)
    assigned = select(ListingAgent.listing_id).where(ListingAgent.agent_id == user.id)
    items = db.scalars(select(Listing).where(or_(Listing.id.in_(owned), Listing.id.in_(assigned))).order_by(Listing.updated_at.desc())).all()
    return [_payload(item) for item in items]


@router.get("/recommendations", response_model=ListingPage)
def recommendations(
    page: int = Query(default=1, ge=1), page_size: int = Query(default=12, ge=1, le=48),
    db: Session = Depends(get_db), user: User = Depends(current_user),
):
    preference = db.get(TenantPreference, user.id)
    filters = preference.filters if preference else {}
    stmt = _search_stmt(
        q=None, division=None, district=None, city=filters.get("city"), thana=None,
        area=filters.get("area"), neighborhood=None,
        min_rent=filters.get("min_rent"), max_rent=filters.get("max_rent"),
        min_bedrooms=filters.get("min_bedrooms"), max_bedrooms=filters.get("max_bedrooms"),
        bathrooms=None, min_area_sqft=None, max_area_sqft=None,
        category=filters.get("category"), property_type=filters.get("property_type"), furnishing=None,
        facilities=[], available_now=False, available_from=None,
    )
    return _page_results(db, stmt, q=None, sort="relevant", page=page, page_size=page_size)


@router.get("/recently-viewed", response_model=list[ListingOut])
def recently_viewed(db: Session = Depends(get_db), user: User = Depends(current_user)):
    items = db.scalars(
        select(Listing).join(RecentlyViewed, RecentlyViewed.listing_id == Listing.id)
        .where(RecentlyViewed.user_id == user.id, Listing.status == "approved", Listing.is_available.is_(True))
        .order_by(RecentlyViewed.viewed_at.desc()).limit(20)
    ).all()
    return [_payload(item) for item in items]


@router.post("", response_model=ListingOut, status_code=status.HTTP_201_CREATED)
def create_listing(data: ListingCreate, db: Session = Depends(get_db), user: User = Depends(current_user)):
    if not (_has_role(db, user, "landlord") or _has_role(db, user, "agent")):
        raise HTTPException(status_code=403, detail="A landlord or agent account is required to publish a property")
    if data.image_urls:
        raise HTTPException(status_code=422, detail="Upload images through the signed media upload flow")
    values = data.model_dump(exclude={"facilities", "image_urls"})
    item = Listing(
        owner_id=user.id,
        **values,
        facilities=", ".join(dict.fromkeys(data.facilities)),
        image_urls="",
        status="pending",
        is_available=True,
    )
    db.add(item)
    db.flush()
    create_notification(db, user.id, "listing_submitted", "Listing submitted", f"{item.title} is waiting for review.", {"listing_id": item.id})
    db.commit()
    db.refresh(item)
    return _payload(item)


@router.get("/{listing_id}", response_model=ListingOut)
def detail(listing_id: int, db: Session = Depends(get_db), user: User | None = Depends(optional_user)):
    item = _get_listing(db, listing_id)
    if item.status != "approved" or not item.is_available:
        if not (user and user.role == "admin") and not (user and _can_manage(db, item, user)):
            raise HTTPException(status_code=404, detail="Property not found")
    item.views += 1
    if user and user.id != item.owner_id:
        viewed = db.get(RecentlyViewed, (user.id, listing_id))
        if viewed:
            viewed.viewed_at = utcnow()
        else:
            db.add(RecentlyViewed(user_id=user.id, listing_id=listing_id, viewed_at=utcnow()))
    db.commit()
    db.refresh(item)
    return _payload(item)


@router.patch("/{listing_id}", response_model=ListingOut)
def update_listing(listing_id: int, data: ListingUpdate, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id, for_update=True)
    if not _can_manage(db, item, user):
        raise HTTPException(status_code=403, detail="You are not authorized to manage this listing")
    values = data.model_dump(exclude_unset=True)
    image_urls = values.pop("image_urls", None)
    facilities = values.pop("facilities", None)
    if image_urls is not None:
        raise HTTPException(status_code=422, detail="Manage images through the signed media upload flow")
    for key, value in values.items():
        setattr(item, key, value)
    if facilities is not None:
        item.facilities = ", ".join(dict.fromkeys(facilities))
    if values:
        item.status = "pending"
        item.verified = False
        item.moderation_note = None
        item.updated_at = utcnow()
    db.commit()
    db.refresh(item)
    return _payload(item)


@router.post("/{listing_id}/media", response_model=ListingOut)
def link_uploaded_media(listing_id: int, data: MediaLinkInput, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id, for_update=True)
    if not _can_manage(db, item, user):
        raise HTTPException(status_code=403, detail="You are not authorized to manage this listing")
    uploaded = verify_uploaded_object(data.storage_key, "property", data.media_type)
    count = db.scalar(select(func.count(ListingMedia.id)).where(ListingMedia.listing_id == listing_id)) or 0
    if count >= 30:
        raise HTTPException(status_code=409, detail="This listing already has the maximum number of media items")
    if data.is_cover:
        db.query(ListingMedia).filter(ListingMedia.listing_id == listing_id).update({ListingMedia.is_cover: False}, synchronize_session=False)
    media = ListingMedia(
        listing_id=listing_id,
        url=uploaded["url"],
        storage_key=data.storage_key,
        media_type=data.media_type,
        position=data.position,
        is_cover=data.is_cover,
    )
    db.add(media)
    item.status = "pending"
    item.verified = False
    item.moderation_note = None
    item.updated_at = utcnow()
    db.commit()
    db.refresh(item)
    return _payload(item)


@router.delete("/{listing_id}/media/{media_id}", response_model=ListingOut)
def unlink_media(listing_id: int, media_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id, for_update=True)
    if not _can_manage(db, item, user):
        raise HTTPException(status_code=403, detail="You are not authorized to manage this listing")
    media = db.scalar(select(ListingMedia).where(ListingMedia.id == media_id, ListingMedia.listing_id == listing_id))
    if not media:
        raise HTTPException(status_code=404, detail="Media item not found")
    db.delete(media)
    item.status = "pending"
    item.verified = False
    item.updated_at = utcnow()
    db.commit()
    db.refresh(item)
    return _payload(item)


@router.patch("/{listing_id}/availability", response_model=ListingOut)
def set_availability(listing_id: int, available: bool, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id, for_update=True)
    if not _can_manage(db, item, user):
        raise HTTPException(status_code=403, detail="You are not authorized to manage this listing")
    if item.status == "closed" and available:
        raise HTTPException(
            status_code=409,
            detail="Edit the listing to submit it for review before making it available again",
        )
    item.is_available = available
    item.updated_at = utcnow()
    db.commit()
    db.refresh(item)
    return _payload(item)


@router.delete("/{listing_id}", status_code=204)
def close_listing(listing_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id, for_update=True)
    if not _can_manage(db, item, user):
        raise HTTPException(status_code=403, detail="You are not authorized to manage this listing")
    item.is_available = False
    item.status = "closed"
    item.updated_at = utcnow()
    db.commit()


@router.post("/{listing_id}/agents", status_code=201)
def authorize_agent(listing_id: int, data: AssignAgentInput, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id)
    if item.owner_id != user.id:
        raise HTTPException(status_code=403, detail="Only the property owner can authorize an agent")
    agent = db.get(User, data.agent_id)
    if not agent or not _has_role(db, agent, "agent"):
        raise HTTPException(status_code=404, detail="Agent account not found")
    existing = db.get(ListingAgent, (listing_id, data.agent_id))
    if not existing:
        db.add(ListingAgent(listing_id=listing_id, agent_id=data.agent_id, authorized_by=user.id))
        create_notification(db, agent.id, "agent_authorized", "Property access granted", f"You can now manage {item.title}.", {"listing_id": item.id})
        db.commit()
    return {"listing_id": listing_id, "agent_id": data.agent_id, "authorized": True}


@router.delete("/{listing_id}/agents/{agent_id}", status_code=204)
def revoke_agent(listing_id: int, agent_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id)
    if item.owner_id != user.id:
        raise HTTPException(status_code=403, detail="Only the property owner can revoke an agent")
    db.execute(delete(ListingAgent).where(ListingAgent.listing_id == listing_id, ListingAgent.agent_id == agent_id))
    db.commit()


@router.put("/{listing_id}/favorite", status_code=204)
def add_favorite(listing_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id)
    if item.status != "approved" or not item.is_available:
        raise HTTPException(status_code=404, detail="Property not found")
    exists = db.execute(select(favorites).where(favorites.c.user_id == user.id, favorites.c.listing_id == listing_id)).first()
    if not exists:
        db.execute(favorites.insert().values(user_id=user.id, listing_id=listing_id))
        db.commit()


@router.delete("/{listing_id}/favorite", status_code=204)
def remove_favorite(listing_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    db.execute(favorites.delete().where(favorites.c.user_id == user.id, favorites.c.listing_id == listing_id))
    db.commit()


@router.post("/{listing_id}/report", response_model=ListingReportOut, status_code=201)
def report_listing(listing_id: int, data: ListingReportCreate, request: Request, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = _get_listing(db, listing_id)
    if item.owner_id == user.id:
        raise HTTPException(status_code=400, detail="You cannot report your own property")
    enforce_limit(db, request, action="listing_report", identity=str(user.id), limit=10, seconds=86400)
    report = ListingReport(listing_id=listing_id, reporter_id=user.id, reason=data.reason, details=data.details)
    db.add(report)
    db.commit()
    db.refresh(report)
    return report


@router.get("/me/favorites", response_model=list[ListingOut])
def my_favorites(db: Session = Depends(get_db), user: User = Depends(current_user)):
    items = db.scalars(
        select(Listing).join(favorites, favorites.c.listing_id == Listing.id)
        .where(favorites.c.user_id == user.id, Listing.status == "approved", Listing.is_available.is_(True))
        .order_by(Listing.created_at.desc())
    ).all()
    return [_payload(item) for item in items]


@router.put("/me/preferences")
def save_preferences(data: PreferenceUpdate, db: Session = Depends(get_db), user: User = Depends(current_user)):
    values = data.model_dump(exclude_unset=True, exclude_none=True)
    if values.get("min_rent") is not None and values.get("max_rent") is not None and values["min_rent"] > values["max_rent"]:
        raise HTTPException(status_code=422, detail="Minimum rent must not exceed maximum rent")
    row = db.get(TenantPreference, user.id)
    if row:
        row.filters = values
        row.updated_at = utcnow()
    else:
        db.add(TenantPreference(user_id=user.id, filters=values, updated_at=utcnow()))
    db.commit()
    return {"filters": values}


@router.get("/me/preferences")
def get_preferences(db: Session = Depends(get_db), user: User = Depends(current_user)):
    row = db.get(TenantPreference, user.id)
    return {"filters": row.filters if row else {}}


@router.get("/admin/pending", response_model=list[ListingOut])
def pending_listings(db: Session = Depends(get_db), _: User = Depends(admin_user)):
    items = db.scalars(select(Listing).where(Listing.status == "pending").order_by(Listing.created_at.asc())).all()
    return [_payload(item) for item in items]


@router.get("/admin/listings", response_model=ListingPage)
def admin_listings(
    q: str | None = None,
    status_filter: str | None = Query(default=None, alias="status", pattern="^(pending|approved|rejected|closed)$"),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=24, ge=1, le=100),
    db: Session = Depends(get_db),
    _: User = Depends(admin_user),
):
    statement = select(Listing)
    if status_filter:
        statement = statement.where(Listing.status == status_filter)
    if q and q.strip():
        pattern = f"%{q.strip()}%"
        statement = statement.where(or_(Listing.title.ilike(pattern), Listing.area.ilike(pattern), Listing.city.ilike(pattern)))
    return _page_results(db, statement, q=q, sort="newest", page=page, page_size=page_size)


@router.patch("/{listing_id}/moderation", response_model=ListingOut)
def moderate_listing(listing_id: int, data: ModerationInput, db: Session = Depends(get_db), _: User = Depends(admin_user)):
    item = _get_listing(db, listing_id, for_update=True)
    item.status = data.status
    item.moderation_note = data.moderation_note
    item.verified = data.status == "approved"
    item.updated_at = utcnow()
    create_notification(
        db,
        item.owner_id,
        "listing_moderation",
        "Listing reviewed",
        f"{item.title} was {data.status}.",
        {"listing_id": item.id, "status": data.status},
    )
    db.commit()
    db.refresh(item)
    return _payload(item)


@router.patch("/{listing_id}/featured", response_model=ListingOut)
def set_featured(listing_id: int, featured: bool, db: Session = Depends(get_db), _: User = Depends(admin_user)):
    item = _get_listing(db, listing_id, for_update=True)
    if item.status != "approved" and featured:
        raise HTTPException(status_code=409, detail="Only approved listings can be featured")
    item.featured = featured
    item.updated_at = utcnow()
    db.commit()
    db.refresh(item)
    return _payload(item)


@router.get("/admin/stats", response_model=DashboardStats)
def admin_stats(db: Session = Depends(get_db), _: User = Depends(admin_user)):
    return DashboardStats(
        users=db.scalar(select(func.count(User.id))) or 0,
        active_listings=db.scalar(select(func.count(Listing.id)).where(Listing.status == "approved", Listing.is_available.is_(True))) or 0,
        pending_listings=db.scalar(select(func.count(Listing.id)).where(Listing.status == "pending")) or 0,
        total_views=db.scalar(select(func.coalesce(func.sum(Listing.views), 0))) or 0,
    )


@router.get("/admin/reports", response_model=list[ListingReportOut])
def admin_reports(db: Session = Depends(get_db), _: User = Depends(admin_user)):
    return db.scalars(select(ListingReport).where(ListingReport.status == "pending").order_by(ListingReport.created_at.asc()).limit(100)).all()


@router.patch("/admin/reports/{report_id}", response_model=ListingReportOut)
def review_report(report_id: int, data: ListingReportUpdate, db: Session = Depends(get_db), admin: User = Depends(admin_user)):
    report = db.get(ListingReport, report_id)
    if not report:
        raise HTTPException(status_code=404, detail="Report not found")
    report.status = data.status
    report.admin_note = data.admin_note
    report.reviewed_by = admin.id
    report.reviewed_at = utcnow()
    db.commit()
    db.refresh(report)
    return report


@router.get("/admin/users", response_model=list[UserOut])
def admin_users(page: int = Query(default=1, ge=1), page_size: int = Query(default=40, ge=1, le=100), db: Session = Depends(get_db), _: User = Depends(admin_user)):
    users = db.scalars(select(User).order_by(User.created_at.desc()).offset((page - 1) * page_size).limit(page_size)).all()
    return [UserOut(
        id=item.id, full_name=item.full_name, phone=item.phone, email=item.email, role=item.role,
        roles=db.scalars(select(user_roles.c.role).where(user_roles.c.user_id == item.id)).all() or [item.role],
        profile_picture_url=item.profile_picture_url, phone_verified=item.phone_verified,
        email_verified=item.email_verified, is_active=item.is_active,
        identity_verified=item.identity_verified,
        preferred_language=item.preferred_language, notification_preferences=item.notification_preferences or {},
        created_at=item.created_at,
    ) for item in users]


@router.patch("/admin/users/{user_id}/status", response_model=UserOut)
def admin_user_status(user_id: int, active: bool, db: Session = Depends(get_db), admin: User = Depends(admin_user)):
    user = db.get(User, user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if user.id == admin.id and not active:
        raise HTTPException(status_code=400, detail="You cannot disable your own account")
    user.is_active = active
    if not active:
        db.execute(delete(AuthSession).where(AuthSession.user_id == user.id))
    db.commit()
    db.refresh(user)
    return UserOut(id=user.id, full_name=user.full_name, phone=user.phone, email=user.email, role=user.role,
                   roles=db.scalars(select(user_roles.c.role).where(user_roles.c.user_id == user.id)).all() or [user.role],
                   profile_picture_url=user.profile_picture_url, phone_verified=user.phone_verified,
                   email_verified=user.email_verified, is_active=user.is_active, preferred_language=user.preferred_language,
                   identity_verified=user.identity_verified,
                   notification_preferences=user.notification_preferences or {}, created_at=user.created_at)
