from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.dependencies import current_user
from app.models import DeviceToken, Notification, User, utcnow
from app.schemas import DeviceTokenInput, NotificationOut

router = APIRouter(prefix="/notifications", tags=["notifications"])


@router.get("", response_model=list[NotificationOut])
def list_notifications(
    unread_only: bool = False,
    page: int = Query(default=1, ge=1),
    page_size: int = Query(default=30, ge=1, le=100),
    db: Session = Depends(get_db),
    user: User = Depends(current_user),
):
    statement = select(Notification).where(Notification.user_id == user.id)
    if unread_only:
        statement = statement.where(Notification.read_at.is_(None))
    return db.scalars(statement.order_by(Notification.created_at.desc()).offset((page - 1) * page_size).limit(page_size)).all()


@router.get("/unread-count")
def unread_count(db: Session = Depends(get_db), user: User = Depends(current_user)):
    count = db.scalar(select(func.count(Notification.id)).where(Notification.user_id == user.id, Notification.read_at.is_(None))) or 0
    return {"count": count}


@router.patch("/{notification_id}/read", response_model=NotificationOut)
def mark_read(notification_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = db.scalar(select(Notification).where(Notification.id == notification_id, Notification.user_id == user.id))
    if not item:
        raise HTTPException(status_code=404, detail="Notification not found")
    item.read_at = item.read_at or utcnow()
    db.commit()
    db.refresh(item)
    return item


@router.post("/read-all", status_code=204)
def read_all(db: Session = Depends(get_db), user: User = Depends(current_user)):
    db.query(Notification).filter(Notification.user_id == user.id, Notification.read_at.is_(None)).update({Notification.read_at: utcnow()}, synchronize_session=False)
    db.commit()


@router.put("/device-token", status_code=204)
def save_device_token(data: DeviceTokenInput, db: Session = Depends(get_db), user: User = Depends(current_user)):
    existing = db.scalar(select(DeviceToken).where(DeviceToken.token == data.token))
    if existing:
        existing.user_id = user.id
        existing.platform = data.platform
    else:
        db.add(DeviceToken(user_id=user.id, token=data.token, platform=data.platform))
    db.commit()


@router.delete("/device-token/{token_id}", status_code=204)
def remove_device_token(token_id: int, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = db.scalar(select(DeviceToken).where(DeviceToken.id == token_id, DeviceToken.user_id == user.id))
    if item:
        db.delete(item)
        db.commit()
