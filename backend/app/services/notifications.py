import json

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.models import DeviceToken, Notification, User


def create_notification(db: Session, user_id: int, kind: str, title: str, body: str, payload: dict | None = None) -> Notification:
    item = Notification(user_id=user_id, kind=kind, title=title, body=body, payload=payload or {})
    db.add(item)
    db.flush()
    preferences = db.get(User, user_id)
    if preferences and preferences.notification_preferences.get("push", True):
        send_push(db, user_id, title, body, payload or {})
    return item


def send_push(db: Session, user_id: int, title: str, body: str, payload: dict) -> None:
    if not settings.firebase_service_account_json:
        return
    try:
        import firebase_admin
        from firebase_admin import credentials, messaging
        app_name = "amargor"
        try:
            app = firebase_admin.get_app(app_name)
        except ValueError:
            source = settings.firebase_service_account_json
            credential_data = json.loads(source) if source.lstrip().startswith("{") else source
            credential = credentials.Certificate(credential_data)
            app = firebase_admin.initialize_app(credential, name=app_name)
        tokens = db.scalars(select(DeviceToken.token).where(DeviceToken.user_id == user_id)).all()
        if not tokens:
            return
        messaging.send_each_for_multicast(
            messaging.MulticastMessage(
                notification=messaging.Notification(title=title, body=body),
                data={str(k): str(v) for k, v in payload.items()},
                tokens=tokens,
            ),
            app=app,
        )
    except Exception:
        # Notifications remain in-app if a push provider is unavailable.
        return
