import hashlib
from datetime import timedelta

from fastapi import HTTPException, Request
from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from app.models import AuthAttempt, utcnow


def enforce_limit(db: Session, request: Request, *, action: str, identity: str, limit: int, seconds: int) -> None:
    address = request.client.host if request.client else "unknown"
    now = utcnow()
    since = now - timedelta(seconds=seconds)
    scopes = (
        (hashlib.sha256(f"{action}:identity:{identity.casefold()}".encode()).hexdigest(), limit),
        (hashlib.sha256(f"{action}:ip:{address}".encode()).hexdigest(), max(limit * 4, limit + 5)),
    )
    for key_hash, cap in scopes:
        used = db.scalar(
            select(func.count(AuthAttempt.id)).where(
                AuthAttempt.action == action,
                AuthAttempt.key_hash == key_hash,
                AuthAttempt.created_at >= since,
            )
        ) or 0
        if used >= cap:
            raise HTTPException(status_code=429, detail="Too many attempts. Please wait and try again.")
    for key_hash, _ in scopes:
        db.add(AuthAttempt(action=action, key_hash=key_hash, created_at=now))
    db.execute(delete(AuthAttempt).where(AuthAttempt.created_at < now - timedelta(days=2)))
    db.commit()
