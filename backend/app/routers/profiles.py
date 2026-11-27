from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import String as SqlString
from sqlalchemy import cast, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.database import get_db
from app.dependencies import current_user
from app.models import CompanyProfile, Listing, OwnerProfile, User, user_roles
from app.schemas import (
    CompanyProfileInput,
    CompanyProfileOut,
    CompanyDirectoryPage,
    OwnerProfileInput,
    OwnerProfileOut,
    PublicCompanyOut,
)

router = APIRouter(prefix="/profiles", tags=["profiles"])
public_router = APIRouter(prefix="/companies", tags=["companies"])


def _company_role_exists():
    return select(user_roles.c.user_id).where(
        user_roles.c.user_id == CompanyProfile.user_id,
        user_roles.c.role == "agent",
    ).exists()


def _active_listing_count():
    return (
        select(func.count(Listing.id))
        .where(
            Listing.owner_id == CompanyProfile.user_id,
            Listing.status == "approved",
            Listing.is_available.is_(True),
        )
        .correlate(CompanyProfile)
        .scalar_subquery()
    )


def _public_company(profile: CompanyProfile, active_listing_count: int) -> PublicCompanyOut:
    return PublicCompanyOut(
        user_id=profile.user_id,
        business_name=profile.business_name,
        description=profile.description,
        city=profile.city,
        service_areas=profile.service_areas or [],
        public_phone=profile.public_phone,
        public_email=profile.public_email,
        website=profile.website,
        office_address=profile.office_address,
        logo_url=profile.logo_url,
        founded_year=profile.founded_year,
        active_listing_count=active_listing_count,
    )


@public_router.get("", response_model=CompanyDirectoryPage)
def list_companies(
    q: str | None = Query(default=None, max_length=120),
    city: str | None = Query(default=None, max_length=120),
    service_area: str | None = Query(default=None, max_length=100),
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=12, ge=1, le=48),
    db: Session = Depends(get_db),
):
    statement = (
        select(CompanyProfile, _active_listing_count().label("active_listing_count"))
        .join(User, User.id == CompanyProfile.user_id)
        .where(
            User.is_active.is_(True),
            CompanyProfile.business_name != "",
            _company_role_exists(),
        )
    )
    if q and q.strip():
        pattern = f"%{q.strip()}%"
        statement = statement.where(
            or_(
                CompanyProfile.business_name.ilike(pattern),
                CompanyProfile.description.ilike(pattern),
                CompanyProfile.city.ilike(pattern),
                cast(CompanyProfile.service_areas, SqlString).ilike(pattern),
            )
        )
    if city and city.strip():
        statement = statement.where(CompanyProfile.city.ilike(f"%{city.strip()}%"))
    if service_area and service_area.strip():
        statement = statement.where(
            cast(CompanyProfile.service_areas, SqlString).ilike(
                f"%{service_area.strip()}%"
            )
        )

    filtered = statement.order_by(None).subquery()
    total = db.scalar(select(func.count()).select_from(filtered)) or 0
    rows = db.execute(
        statement.order_by(
            _active_listing_count().desc(), CompanyProfile.business_name.asc()
        )
        .offset((page - 1) * page_size)
        .limit(page_size)
    ).all()
    return CompanyDirectoryPage(
        items=[_public_company(profile, count) for profile, count in rows],
        total=total,
        page=page,
        page_size=page_size,
    )


@public_router.get("/{company_id}", response_model=PublicCompanyOut)
def get_public_company(company_id: int, db: Session = Depends(get_db)):
    profile = db.scalar(
        select(CompanyProfile)
        .join(User, User.id == CompanyProfile.user_id)
        .where(
            CompanyProfile.user_id == company_id,
            User.is_active.is_(True),
            CompanyProfile.business_name != "",
            _company_role_exists(),
        )
    )
    if profile is None:
        raise HTTPException(status_code=404, detail="Company not found")
    active_count = db.scalar(
        select(func.count(Listing.id)).where(
            Listing.owner_id == company_id,
            Listing.status == "approved",
            Listing.is_available.is_(True),
        )
    ) or 0
    return _public_company(profile, active_count)


def _require_role(db: Session, user: User, role: str) -> None:
    if not db.scalar(
        select(user_roles.c.user_id).where(
            user_roles.c.user_id == user.id, user_roles.c.role == role
        )
    ):
        raise HTTPException(
            status_code=403, detail=f"A {role} role is required for this profile"
        )


def _values(data: OwnerProfileInput | CompanyProfileInput) -> dict:
    values = data.model_dump()
    for key in ("website", "logo_url"):
        if values.get(key) is not None:
            values[key] = str(values[key])
    return values


@router.get("/owner", response_model=OwnerProfileOut)
def get_owner_profile(
    db: Session = Depends(get_db), user: User = Depends(current_user)
):
    _require_role(db, user, "landlord")
    return db.get(OwnerProfile, user.id) or OwnerProfileOut(user_id=user.id)


@router.put("/owner", response_model=OwnerProfileOut)
def update_owner_profile(
    data: OwnerProfileInput,
    db: Session = Depends(get_db),
    user: User = Depends(current_user),
):
    _require_role(db, user, "landlord")
    profile = db.get(OwnerProfile, user.id)
    if profile is None:
        profile = OwnerProfile(user_id=user.id)
        db.add(profile)
    for key, value in _values(data).items():
        setattr(profile, key, value)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Could not save owner profile")
    db.refresh(profile)
    return profile


@router.get("/company", response_model=CompanyProfileOut)
def get_company_profile(
    db: Session = Depends(get_db), user: User = Depends(current_user)
):
    _require_role(db, user, "agent")
    return db.get(CompanyProfile, user.id) or CompanyProfileOut(
        user_id=user.id,
        business_name="",
        contact_name="",
        city="",
    )


@router.put("/company", response_model=CompanyProfileOut)
def update_company_profile(
    data: CompanyProfileInput,
    db: Session = Depends(get_db),
    user: User = Depends(current_user),
):
    _require_role(db, user, "agent")
    profile = db.get(CompanyProfile, user.id)
    if profile is None:
        profile = CompanyProfile(user_id=user.id)
        db.add(profile)
    for key, value in _values(data).items():
        setattr(profile, key, value)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Could not save company profile")
    db.refresh(profile)
    return profile
