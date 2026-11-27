"""Create or promote an administrator from an interactive, local command."""
from getpass import getpass

from sqlalchemy import select

from app.database import SessionLocal
from app.models import User, user_roles
from app.routers.auth import normalize_bd_phone
from app.security import hash_password


def main():
    name = input("Administrator name: ").strip()
    phone = normalize_bd_phone(input("Bangladesh phone: ").strip())
    password = getpass("Password (minimum 12 characters): ")
    if len(password) < 12:
        raise SystemExit("Administrator password must be at least 12 characters")
    with SessionLocal() as db:
        user = db.scalar(select(User).where(User.phone == phone))
        if user is None:
            user = User(full_name=name, phone=phone, password_hash=hash_password(password), role="admin")
            db.add(user)
            db.flush()
        else:
            user.full_name = name
            user.role = "admin"
            user.password_hash = hash_password(password)
            user.is_active = True
        existing = db.scalar(
            select(user_roles.c.user_id).where(
                user_roles.c.user_id == user.id,
                user_roles.c.role == "admin",
            )
        )
        if not existing:
            db.execute(user_roles.insert().values(user_id=user.id, role="admin"))
        db.commit()
    print("Administrator account is ready.")


if __name__ == "__main__":
    main()
