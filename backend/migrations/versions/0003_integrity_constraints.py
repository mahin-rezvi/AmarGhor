"""Enforce core marketplace invariants in the database."""
from alembic import op

revision = "0003_integrity_constraints"
down_revision = "0002_marketplace"
branch_labels = None
depends_on = None


def upgrade():
    op.create_check_constraint(
        "ck_auth_sessions_expiry_after_creation",
        "auth_sessions",
        "expires_at > created_at",
    )
    op.create_check_constraint(
        "ck_otp_challenges_attempts_nonnegative",
        "otp_challenges",
        "attempts >= 0",
    )
    op.create_check_constraint("ck_listings_rent_positive", "listings", "rent_bdt > 0")
    op.create_check_constraint(
        "ck_listings_charges_nonnegative",
        "listings",
        "advance_bdt >= 0 AND service_charge_bdt >= 0 "
        "AND (deposit_bdt IS NULL OR deposit_bdt >= 0) "
        "AND (electricity_charge_bdt IS NULL OR electricity_charge_bdt >= 0) "
        "AND (gas_charge_bdt IS NULL OR gas_charge_bdt >= 0) "
        "AND (water_charge_bdt IS NULL OR water_charge_bdt >= 0) "
        "AND (other_charges_bdt IS NULL OR other_charges_bdt >= 0)",
    )
    op.create_check_constraint(
        "ck_listings_dimensions_nonnegative",
        "listings",
        "bedrooms BETWEEN 0 AND 30 AND bathrooms BETWEEN 0 AND 30 "
        "AND floor_area_sqft >= 0 AND balconies BETWEEN 0 AND 30",
    )
    op.create_check_constraint(
        "ck_listings_views_nonnegative", "listings", "views >= 0"
    )
    op.create_check_constraint(
        "ck_listing_media_position_nonnegative", "listing_media", "position >= 0"
    )
    op.create_check_constraint(
        "ck_listing_media_type",
        "listing_media",
        "media_type IN ('image', 'video')",
    )
    op.create_check_constraint(
        "ck_messages_body_not_blank", "messages", "length(trim(body)) > 0"
    )
    op.create_check_constraint(
        "ck_visit_appointments_status",
        "visit_appointments",
        "status IN ('requested', 'confirmed', 'declined', 'cancelled', 'completed')",
    )


def downgrade():
    for constraint, table in (
        ("ck_visit_appointments_status", "visit_appointments"),
        ("ck_messages_body_not_blank", "messages"),
        ("ck_listing_media_type", "listing_media"),
        ("ck_listing_media_position_nonnegative", "listing_media"),
        ("ck_listings_views_nonnegative", "listings"),
        ("ck_listings_dimensions_nonnegative", "listings"),
        ("ck_listings_charges_nonnegative", "listings"),
        ("ck_listings_rent_positive", "listings"),
        ("ck_otp_challenges_attempts_nonnegative", "otp_challenges"),
        ("ck_auth_sessions_expiry_after_creation", "auth_sessions"),
    ):
        op.drop_constraint(constraint, table, type_="check")
