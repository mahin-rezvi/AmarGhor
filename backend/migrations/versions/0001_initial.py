"""Original AmarGhor user, listing and favorite tables."""
from alembic import op
import sqlalchemy as sa

revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "users",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("full_name", sa.String(120), nullable=False),
        sa.Column("phone", sa.String(20), nullable=False),
        sa.Column("email", sa.String(254), nullable=True),
        sa.Column("password_hash", sa.String(255), nullable=False),
        sa.Column("role", sa.String(20), server_default="tenant", nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )
    op.create_index("ix_users_phone", "users", ["phone"], unique=True)
    op.create_index("ix_users_email", "users", ["email"], unique=True)

    op.create_table(
        "listings",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("owner_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("title", sa.String(180), nullable=False),
        sa.Column("description", sa.Text(), nullable=False),
        sa.Column("division", sa.String(80), nullable=False),
        sa.Column("district", sa.String(80), nullable=False),
        sa.Column("city", sa.String(80), nullable=False),
        sa.Column("thana", sa.String(80), server_default="", nullable=False),
        sa.Column("area", sa.String(120), nullable=False),
        sa.Column("property_type", sa.String(40), server_default="Apartment", nullable=False),
        sa.Column("category", sa.String(40), server_default="Family", nullable=False),
        sa.Column("rent_bdt", sa.Integer(), nullable=False),
        sa.Column("advance_bdt", sa.Integer(), server_default="0", nullable=False),
        sa.Column("deposit_bdt", sa.Integer(), server_default="0", nullable=False),
        sa.Column("service_charge_bdt", sa.Integer(), server_default="0", nullable=False),
        sa.Column("bedrooms", sa.Integer(), server_default="1", nullable=False),
        sa.Column("bathrooms", sa.Integer(), server_default="1", nullable=False),
        sa.Column("floor_area_sqft", sa.Integer(), server_default="0", nullable=False),
        sa.Column("floor_number", sa.Integer(), nullable=True),
        sa.Column("balconies", sa.Integer(), server_default="0", nullable=False),
        sa.Column("furnishing", sa.String(30), server_default="Unfurnished", nullable=False),
        sa.Column("facilities", sa.Text(), server_default="", nullable=False),
        sa.Column("image_urls", sa.Text(), server_default="", nullable=False),
        sa.Column("available_from", sa.Date(), nullable=True),
        sa.Column("verified", sa.Boolean(), server_default=sa.false(), nullable=False),
        sa.Column("featured", sa.Boolean(), server_default=sa.false(), nullable=False),
        sa.Column("status", sa.String(20), server_default="pending", nullable=False),
        sa.Column("views", sa.Integer(), server_default="0", nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )
    for column in ("owner_id", "title", "division", "district", "city", "area", "category", "rent_bdt", "status", "created_at"):
        op.create_index(f"ix_listings_{column}", "listings", [column])

    op.create_table(
        "favorites",
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("listing_id", sa.Integer(), sa.ForeignKey("listings.id", ondelete="CASCADE"), primary_key=True),
    )


def downgrade():
    op.drop_table("favorites")
    op.drop_table("listings")
    op.drop_table("users")
