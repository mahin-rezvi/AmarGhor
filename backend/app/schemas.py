from datetime import date, datetime
from typing import Any, Literal

from pydantic import (
    AnyHttpUrl,
    BaseModel,
    ConfigDict,
    EmailStr,
    Field,
    field_validator,
    model_validator,
)

Role = Literal["tenant", "landlord", "agent"]
RentalCategory = Literal["Family", "Bachelor", "Sublet", "Shared Room"]
PropertyType = Literal["Apartment", "Independent House", "Room", "Shared Room", "Studio", "Other"]


class RegisterInput(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    phone: str = Field(min_length=10, max_length=20)
    email: EmailStr | None = None
    password: str = Field(min_length=10, max_length=128)
    role: Role = "tenant"
    preferred_language: Literal["en", "bn"] = "en"


class LoginInput(BaseModel):
    identifier: str = Field(min_length=3, max_length=254)
    password: str


class GoogleAuthInput(BaseModel):
    id_token: str = Field(min_length=20, max_length=8192)
    phone: str | None = Field(default=None, min_length=10, max_length=20)
    role: Role = "tenant"
    preferred_language: Literal["en", "bn"] = "en"


class UserOut(BaseModel):
    id: int
    full_name: str
    phone: str
    email: str | None
    role: str
    roles: list[str] = Field(default_factory=list)
    profile_picture_url: str | None = None
    phone_verified: bool = False
    email_verified: bool = False
    identity_verified: bool = False
    is_active: bool = True
    preferred_language: str = "en"
    notification_preferences: dict[str, bool] = Field(default_factory=dict)
    created_at: datetime
    model_config = ConfigDict(from_attributes=True)


class AuthOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    # Mobile clients keep this in platform secure storage; web clients use the HttpOnly cookie.
    refresh_token: str | None = None
    user: UserOut


class RefreshInput(BaseModel):
    refresh_token: str | None = None


class RoleSwitchInput(BaseModel):
    role: Literal["tenant", "landlord", "agent"]


class RoleAddInput(BaseModel):
    role: Literal["tenant", "landlord", "agent"]


class ProfileUpdate(BaseModel):
    full_name: str | None = Field(default=None, min_length=2, max_length=120)
    email: EmailStr | None = None
    profile_picture_url: str | None = Field(default=None, max_length=1024)
    preferred_language: Literal["en", "bn"] | None = None
    notification_preferences: dict[str, bool] | None = None


class OwnerProfileInput(BaseModel):
    about: str = Field(default="", max_length=2000)
    public_phone: str | None = Field(default=None, min_length=7, max_length=20)
    public_email: EmailStr | None = None
    whatsapp: str | None = Field(default=None, min_length=7, max_length=20)
    public_address: str | None = Field(default=None, max_length=300)
    city: str | None = Field(default=None, max_length=120)
    website: AnyHttpUrl | None = None
    preferred_contact: Literal["messages", "phone", "email", "whatsapp"] = "messages"


class OwnerProfileOut(OwnerProfileInput):
    user_id: int
    updated_at: datetime | None = None
    model_config = ConfigDict(from_attributes=True)


class CompanyProfileInput(BaseModel):
    business_name: str = Field(min_length=2, max_length=180)
    legal_name: str | None = Field(default=None, max_length=180)
    registration_number: str | None = Field(default=None, max_length=100)
    contact_name: str = Field(min_length=2, max_length=120)
    public_phone: str | None = Field(default=None, min_length=7, max_length=20)
    public_email: EmailStr | None = None
    website: AnyHttpUrl | None = None
    office_address: str | None = Field(default=None, max_length=2000)
    city: str = Field(min_length=2, max_length=120)
    service_areas: list[str] = Field(default_factory=list, max_length=30)
    description: str = Field(default="", max_length=3000)
    logo_url: AnyHttpUrl | None = None
    founded_year: int | None = Field(default=None, ge=1800, le=2100)

    @field_validator("service_areas")
    @classmethod
    def normalize_service_areas(cls, areas: list[str]) -> list[str]:
        normalized = list(dict.fromkeys(area.strip() for area in areas if area.strip()))
        if any(len(area) > 100 for area in normalized):
            raise ValueError("Service areas must be 100 characters or fewer")
        return normalized


class CompanyProfileOut(BaseModel):
    user_id: int
    business_name: str = ""
    legal_name: str | None = None
    registration_number: str | None = None
    contact_name: str = ""
    public_phone: str | None = None
    public_email: str | None = None
    website: str | None = None
    office_address: str | None = None
    city: str = ""
    service_areas: list[str] = Field(default_factory=list)
    description: str = ""
    logo_url: str | None = None
    founded_year: int | None = None
    updated_at: datetime | None = None
    model_config = ConfigDict(from_attributes=True)


class PublicCompanyOut(BaseModel):
    user_id: int
    business_name: str
    description: str
    city: str
    service_areas: list[str] = Field(default_factory=list)
    public_phone: str | None = None
    public_email: str | None = None
    website: str | None = None
    office_address: str | None = None
    logo_url: str | None = None
    founded_year: int | None = None
    active_listing_count: int


class CompanyDirectoryPage(BaseModel):
    items: list[PublicCompanyOut]
    total: int
    page: int
    page_size: int


class PasswordChange(BaseModel):
    current_password: str
    new_password: str = Field(min_length=10, max_length=128)


class OtpSendInput(BaseModel):
    phone: str = Field(min_length=10, max_length=20)
    purpose: Literal["phone_verification", "password_reset"]


class OtpVerifyInput(BaseModel):
    phone: str = Field(min_length=10, max_length=20)
    purpose: Literal["phone_verification", "password_reset"]
    code: str = Field(min_length=6, max_length=6)


class OtpSentOut(BaseModel):
    message: str
    development_mode: bool = False
    development_code: str | None = None


class PasswordResetInput(OtpVerifyInput):
    new_password: str = Field(min_length=10, max_length=128)


class ListingCreate(BaseModel):
    title: str = Field(min_length=8, max_length=180)
    description: str = Field(min_length=30, max_length=10000)
    division: str = Field(min_length=2, max_length=80)
    district: str = Field(min_length=2, max_length=80)
    city: str = Field(min_length=2, max_length=80)
    thana: str = Field(default="", max_length=80)
    area: str = Field(min_length=2, max_length=120)
    neighborhood: str = Field(default="", max_length=120)
    public_address: str | None = Field(default=None, max_length=500)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    property_type: PropertyType = "Apartment"
    category: RentalCategory = "Family"
    rent_bdt: int = Field(gt=0, le=100_000_000)
    advance_bdt: int = Field(default=0, ge=0)
    deposit_bdt: int | None = Field(default=None, ge=0)
    service_charge_bdt: int = Field(default=0, ge=0)
    electricity_charge_bdt: int | None = Field(default=None, ge=0)
    gas_charge_bdt: int | None = Field(default=None, ge=0)
    water_charge_bdt: int | None = Field(default=None, ge=0)
    other_charges_bdt: int | None = Field(default=None, ge=0)
    bedrooms: int = Field(ge=0, le=30)
    bathrooms: int = Field(ge=0, le=30)
    floor_area_sqft: int = Field(gt=0, le=1_000_000)
    floor_number: int | None = None
    balconies: int = Field(default=0, ge=0, le=30)
    furnishing: Literal["Furnished", "Semi-furnished", "Unfurnished"] = "Unfurnished"
    facilities: list[str] = Field(default_factory=list, max_length=40)
    image_urls: list[str] = Field(default_factory=list, max_length=30)
    available_from: date | None = None

    @field_validator("image_urls")
    @classmethod
    def validate_images(cls, images: list[str]) -> list[str]:
        if any(not image.startswith(("https://", "http://")) for image in images):
            raise ValueError("Property images must use HTTP or HTTPS URLs")
        return images

    @model_validator(mode="after")
    def validate_coordinates(self):
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError("Latitude and longitude must be provided together")
        return self


class ListingUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=8, max_length=180)
    description: str | None = Field(default=None, min_length=30, max_length=10000)
    division: str | None = None
    district: str | None = None
    city: str | None = None
    thana: str | None = None
    area: str | None = None
    neighborhood: str | None = None
    public_address: str | None = None
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    property_type: PropertyType | None = None
    category: RentalCategory | None = None
    rent_bdt: int | None = Field(default=None, gt=0)
    advance_bdt: int | None = Field(default=None, ge=0)
    deposit_bdt: int | None = Field(default=None, ge=0)
    service_charge_bdt: int | None = Field(default=None, ge=0)
    electricity_charge_bdt: int | None = Field(default=None, ge=0)
    gas_charge_bdt: int | None = Field(default=None, ge=0)
    water_charge_bdt: int | None = Field(default=None, ge=0)
    other_charges_bdt: int | None = Field(default=None, ge=0)
    bedrooms: int | None = Field(default=None, ge=0, le=30)
    bathrooms: int | None = Field(default=None, ge=0, le=30)
    floor_area_sqft: int | None = Field(default=None, gt=0)
    floor_number: int | None = None
    balconies: int | None = Field(default=None, ge=0, le=30)
    furnishing: Literal["Furnished", "Semi-furnished", "Unfurnished"] | None = None
    facilities: list[str] | None = None
    image_urls: list[str] | None = None
    available_from: date | None = None
    is_available: bool | None = None

    @model_validator(mode="after")
    def validate_coordinates(self):
        coordinates = self.model_fields_set.intersection({"latitude", "longitude"})
        if coordinates and len(coordinates) != 2:
            raise ValueError("Latitude and longitude must be provided together")
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError("Latitude and longitude must be provided together")
        return self


class ListingOut(BaseModel):
    id: int
    owner_id: int
    owner_name: str
    owner_verified: bool
    title: str
    description: str
    division: str
    district: str
    city: str
    thana: str
    area: str
    neighborhood: str
    public_address: str | None
    latitude: float | None
    longitude: float | None
    property_type: str
    category: str
    rent_bdt: int
    advance_bdt: int
    deposit_bdt: int | None
    service_charge_bdt: int
    electricity_charge_bdt: int | None
    gas_charge_bdt: int | None
    water_charge_bdt: int | None
    other_charges_bdt: int | None
    bedrooms: int
    bathrooms: int
    floor_area_sqft: int
    floor_number: int | None
    balconies: int
    furnishing: str
    facilities: list[str]
    images: list[str]
    videos: list[str] = Field(default_factory=list)
    available_from: date | None
    is_available: bool
    verified: bool
    featured: bool
    status: str
    moderation_note: str | None = None
    views: int
    created_at: datetime
    updated_at: datetime


class ListingPage(BaseModel):
    items: list[ListingOut]
    total: int
    page: int
    page_size: int


class ModerationInput(BaseModel):
    status: Literal["approved", "rejected"]
    moderation_note: str | None = Field(default=None, max_length=1000)


class AssignAgentInput(BaseModel):
    agent_id: int


class PreferenceUpdate(BaseModel):
    min_rent: int | None = Field(default=None, ge=0)
    max_rent: int | None = Field(default=None, ge=0)
    min_bedrooms: int | None = Field(default=None, ge=0)
    max_bedrooms: int | None = Field(default=None, ge=0)
    category: RentalCategory | None = None
    property_type: PropertyType | None = None
    city: str | None = None
    area: str | None = None


class ConversationCreate(BaseModel):
    listing_id: int
    first_message: str = Field(min_length=1, max_length=4000)


class MessageCreate(BaseModel):
    body: str = Field(min_length=1, max_length=4000)


class MessageOut(BaseModel):
    id: int
    conversation_id: int
    sender_id: int
    body: str
    created_at: datetime
    read_at: datetime | None


class ConversationOut(BaseModel):
    id: int
    listing_id: int
    tenant_id: int
    landlord_id: int
    created_at: datetime
    updated_at: datetime
    last_message: MessageOut | None = None
    listing_title: str | None = None
    other_party_name: str | None = None


class AppointmentCreate(BaseModel):
    listing_id: int
    visit_at: datetime
    note: str | None = Field(default=None, max_length=500)


class AppointmentUpdate(BaseModel):
    status: Literal["confirmed", "declined", "cancelled", "completed"]


class AppointmentOut(BaseModel):
    id: int
    listing_id: int
    tenant_id: int
    owner_id: int
    visit_at: datetime
    status: str
    note: str | None
    created_at: datetime
    model_config = ConfigDict(from_attributes=True)


class NotificationOut(BaseModel):
    id: int
    kind: str
    title: str
    body: str
    payload: dict[str, Any]
    created_at: datetime
    read_at: datetime | None
    model_config = ConfigDict(from_attributes=True)


class DeviceTokenInput(BaseModel):
    token: str = Field(min_length=20, max_length=512)
    platform: Literal["android", "web"]


class MediaSignInput(BaseModel):
    filename: str = Field(min_length=1, max_length=255)
    content_type: Literal["image/jpeg", "image/png", "image/webp", "video/mp4"]
    size_bytes: int = Field(gt=0, le=100_000_000)
    purpose: Literal["property", "avatar"] = "property"


class MediaSignOut(BaseModel):
    upload_url: str
    public_url: str
    storage_key: str
    method: str = "PUT"
    headers: dict[str, str]


class MediaLinkInput(BaseModel):
    storage_key: str = Field(min_length=20, max_length=1024)
    position: int = Field(default=0, ge=0, le=29)
    is_cover: bool = False
    media_type: Literal["image", "video"] = "image"


class DashboardStats(BaseModel):
    users: int
    active_listings: int
    pending_listings: int
    total_views: int


class ListingReportCreate(BaseModel):
    reason: Literal["fake", "incorrect_information", "unavailable", "scam", "other"]
    details: str | None = Field(default=None, max_length=1000)


class ListingReportUpdate(BaseModel):
    status: Literal["reviewed", "dismissed", "action_taken"]
    admin_note: str | None = Field(default=None, max_length=1000)


class ListingReportOut(BaseModel):
    id: int
    listing_id: int
    reporter_id: int
    reason: str
    details: str | None
    status: str
    admin_note: str | None
    created_at: datetime
    reviewed_at: datetime | None
    model_config = ConfigDict(from_attributes=True)


class SessionOut(BaseModel):
    id: str
    created_at: datetime
    expires_at: datetime
    revoked_at: datetime | None
    user_agent: str | None
