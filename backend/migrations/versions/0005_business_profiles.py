"""Add editable landlord and real estate company profiles."""
from alembic import op
import sqlalchemy as sa

revision = "0005_business_profiles"
down_revision = "0004_google_identity"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "owner_profiles",
        sa.Column(
            "user_id",
            sa.Integer(),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("about", sa.Text(), nullable=False, server_default=""),
        sa.Column("public_phone", sa.String(length=20), nullable=True),
        sa.Column("public_email", sa.String(length=254), nullable=True),
        sa.Column("whatsapp", sa.String(length=20), nullable=True),
        sa.Column("public_address", sa.String(length=300), nullable=True),
        sa.Column("city", sa.String(length=120), nullable=True),
        sa.Column("website", sa.String(length=2048), nullable=True),
        sa.Column(
            "preferred_contact",
            sa.String(length=20),
            nullable=False,
            server_default="messages",
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_table(
        "company_profiles",
        sa.Column(
            "user_id",
            sa.Integer(),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("business_name", sa.String(length=180), nullable=False),
        sa.Column("legal_name", sa.String(length=180), nullable=True),
        sa.Column("registration_number", sa.String(length=100), nullable=True),
        sa.Column("contact_name", sa.String(length=120), nullable=False),
        sa.Column("public_phone", sa.String(length=20), nullable=True),
        sa.Column("public_email", sa.String(length=254), nullable=True),
        sa.Column("website", sa.String(length=2048), nullable=True),
        sa.Column("office_address", sa.Text(), nullable=True),
        sa.Column("city", sa.String(length=120), nullable=False),
        sa.Column(
            "service_areas",
            sa.JSON(),
            nullable=False,
            server_default=sa.text("'[]'"),
        ),
        sa.Column("description", sa.Text(), nullable=False, server_default=""),
        sa.Column("logo_url", sa.String(length=1024), nullable=True),
        sa.Column("founded_year", sa.Integer(), nullable=True),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.CheckConstraint(
            "founded_year IS NULL OR founded_year BETWEEN 1800 AND 2100",
            name="ck_company_profiles_founded_year",
        ),
    )


def downgrade():
    op.drop_table("company_profiles")
    op.drop_table("owner_profiles")
