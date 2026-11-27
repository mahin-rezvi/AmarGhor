from datetime import timedelta
from datetime import timezone

import jwt
from fastapi import APIRouter, Depends, HTTPException, Query, Request, WebSocket, WebSocketDisconnect
from jwt import PyJWTError
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.database import SessionLocal, get_db
from app.dependencies import current_user
from app.models import AuthSession, Conversation, Listing, Message, Notification, User, VisitAppointment, utcnow
from app.schemas import (
    AppointmentCreate,
    AppointmentOut,
    AppointmentUpdate,
    ConversationCreate,
    ConversationOut,
    MessageCreate,
    MessageOut,
)
from app.services.notifications import create_notification
from app.services.rate_limit import enforce_limit
from app.services.websockets import conversation_sockets

router = APIRouter(tags=["messages and visits"])


def _expired(expires_at) -> bool:
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    return expires_at <= utcnow()


def _member(conversation: Conversation, user_id: int) -> bool:
    return user_id in (conversation.tenant_id, conversation.landlord_id)


def _message_out(message: Message) -> MessageOut:
    return MessageOut(id=message.id, conversation_id=message.conversation_id, sender_id=message.sender_id,
                      body=message.body, created_at=message.created_at, read_at=message.read_at)


def _conversation_out(db: Session, conversation: Conversation, user: User) -> ConversationOut:
    last = db.scalar(select(Message).where(Message.conversation_id == conversation.id).order_by(Message.created_at.desc()).limit(1))
    listing = db.get(Listing, conversation.listing_id)
    other_id = conversation.landlord_id if user.id == conversation.tenant_id else conversation.tenant_id
    other = db.get(User, other_id)
    return ConversationOut(
        id=conversation.id,
        listing_id=conversation.listing_id,
        tenant_id=conversation.tenant_id,
        landlord_id=conversation.landlord_id,
        created_at=conversation.created_at,
        updated_at=conversation.updated_at,
        last_message=_message_out(last) if last else None,
        listing_title=listing.title if listing else None,
        other_party_name=other.full_name if other else None,
    )


@router.post("/api/v1/conversations", response_model=ConversationOut, status_code=201)
def start_conversation(data: ConversationCreate, request: Request, db: Session = Depends(get_db), user: User = Depends(current_user)):
    listing = db.get(Listing, data.listing_id)
    if not listing or listing.status != "approved" or not listing.is_available:
        raise HTTPException(status_code=404, detail="Property is not available")
    if listing.owner_id == user.id:
        raise HTTPException(status_code=400, detail="You cannot message yourself about your property")
    if not data.first_message.strip():
        raise HTTPException(status_code=422, detail="Message cannot be blank")
    enforce_limit(db, request, action="new_conversation", identity=str(user.id), limit=20, seconds=3600)
    conversation = db.scalar(select(Conversation).where(Conversation.listing_id == listing.id, Conversation.tenant_id == user.id))
    if not conversation:
        conversation = Conversation(listing_id=listing.id, tenant_id=user.id, landlord_id=listing.owner_id)
        db.add(conversation)
        db.flush()
    message = Message(conversation_id=conversation.id, sender_id=user.id, body=data.first_message.strip())
    db.add(message)
    conversation.updated_at = utcnow()
    create_notification(db, listing.owner_id, "message", "New property inquiry", f"{user.full_name} sent a message about {listing.title}.", {"conversation_id": conversation.id, "listing_id": listing.id})
    db.commit()
    db.refresh(conversation)
    db.refresh(message)
    return _conversation_out(db, conversation, user)


@router.get("/api/v1/conversations", response_model=list[ConversationOut])
def list_conversations(db: Session = Depends(get_db), user: User = Depends(current_user)):
    rows = db.scalars(
        select(Conversation).where((Conversation.tenant_id == user.id) | (Conversation.landlord_id == user.id))
        .order_by(Conversation.updated_at.desc()).limit(100)
    ).all()
    return [_conversation_out(db, row, user) for row in rows]


def _conversation_for_user(db: Session, conversation_id: int, user: User) -> Conversation:
    conversation = db.get(Conversation, conversation_id)
    if not conversation or not _member(conversation, user.id):
        raise HTTPException(status_code=404, detail="Conversation not found")
    return conversation


@router.get("/api/v1/conversations/{conversation_id}/messages", response_model=list[MessageOut])
def list_messages(
    conversation_id: int,
    before_id: int | None = Query(default=None, ge=1),
    limit: int = Query(default=50, ge=1, le=100),
    db: Session = Depends(get_db), user: User = Depends(current_user),
):
    _conversation_for_user(db, conversation_id, user)
    statement = select(Message).where(Message.conversation_id == conversation_id)
    if before_id:
        statement = statement.where(Message.id < before_id)
    rows = db.scalars(statement.order_by(Message.id.desc()).limit(limit)).all()
    rows.reverse()
    read_at = utcnow()
    db.query(Message).filter(Message.conversation_id == conversation_id, Message.sender_id != user.id, Message.read_at.is_(None)).update({Message.read_at: read_at}, synchronize_session=False)
    for row in rows:
        if row.sender_id != user.id and row.read_at is None:
            row.read_at = read_at
    db.commit()
    return [_message_out(row) for row in rows]


@router.post("/api/v1/conversations/{conversation_id}/messages", response_model=MessageOut, status_code=201)
async def send_message(conversation_id: int, data: MessageCreate, request: Request, db: Session = Depends(get_db), user: User = Depends(current_user)):
    conversation = _conversation_for_user(db, conversation_id, user)
    body = data.body.strip()
    if not body:
        raise HTTPException(status_code=422, detail="Message cannot be blank")
    enforce_limit(db, request, action="send_message", identity=str(user.id), limit=60, seconds=3600)
    message = Message(conversation_id=conversation.id, sender_id=user.id, body=body)
    conversation.updated_at = utcnow()
    db.add(message)
    recipient = conversation.landlord_id if user.id == conversation.tenant_id else conversation.tenant_id
    listing = db.get(Listing, conversation.listing_id)
    create_notification(db, recipient, "message", "New message", f"New message about {listing.title if listing else 'a property'}.", {"conversation_id": conversation.id})
    db.commit()
    db.refresh(message)
    result = _message_out(message)
    await conversation_sockets.broadcast(conversation.id, {"type": "message", "message": result.model_dump(mode="json")})
    return result


@router.websocket("/api/v1/ws/conversations/{conversation_id}")
async def conversation_websocket(websocket: WebSocket, conversation_id: int, token: str | None = None):
    origin = websocket.headers.get("origin")
    if origin and origin not in settings.allowed_origins:
        await websocket.close(code=4403)
        return
    try:
        if not token:
            raise ValueError("missing access token")
        claims = jwt.decode(token, settings.jwt_secret, algorithms=["HS256"])
        user_id = int(claims["sub"])
        session_id = str(claims["sid"])
    except (PyJWTError, ValueError, KeyError):
        await websocket.close(code=4401)
        return
    with SessionLocal() as db:
        auth_session = db.get(AuthSession, session_id)
        conversation = db.get(Conversation, conversation_id)
        if (not auth_session or auth_session.user_id != user_id or auth_session.revoked_at is not None
                or _expired(auth_session.expires_at) or not conversation or not _member(conversation, user_id)):
            await websocket.close(code=4403)
            return
    await conversation_sockets.connect(conversation_id, websocket)
    try:
        while True:
            message = await websocket.receive_text()
            if message == "ping":
                await websocket.send_json({"type": "pong"})
    except WebSocketDisconnect:
        conversation_sockets.disconnect(conversation_id, websocket)


@router.post("/api/v1/appointments", response_model=AppointmentOut, status_code=201)
def request_visit(data: AppointmentCreate, request: Request, db: Session = Depends(get_db), user: User = Depends(current_user)):
    listing = db.get(Listing, data.listing_id)
    if not listing or listing.status != "approved" or not listing.is_available:
        raise HTTPException(status_code=404, detail="Property is not available")
    if listing.owner_id == user.id:
        raise HTTPException(status_code=400, detail="You cannot request a visit to your own property")
    visit_time = data.visit_at
    if visit_time.tzinfo is None:
        raise HTTPException(status_code=422, detail="Visit time must include a timezone")
    if visit_time <= utcnow() or visit_time > utcnow() + timedelta(days=90):
        raise HTTPException(status_code=422, detail="Choose a future visit time within the next 90 days")
    enforce_limit(db, request, action="visit_request", identity=str(user.id), limit=10, seconds=86400)
    item = VisitAppointment(listing_id=listing.id, tenant_id=user.id, owner_id=listing.owner_id, visit_at=visit_time, note=data.note)
    db.add(item)
    db.flush()
    create_notification(db, listing.owner_id, "visit_request", "Property visit requested", f"{user.full_name} requested to visit {listing.title}.", {"appointment_id": item.id, "listing_id": listing.id})
    db.commit()
    db.refresh(item)
    return item


@router.get("/api/v1/appointments", response_model=list[AppointmentOut])
def list_visits(db: Session = Depends(get_db), user: User = Depends(current_user)):
    rows = db.scalars(
        select(VisitAppointment).where((VisitAppointment.tenant_id == user.id) | (VisitAppointment.owner_id == user.id))
        .order_by(VisitAppointment.visit_at.asc()).limit(100)
    ).all()
    return rows


@router.patch("/api/v1/appointments/{appointment_id}", response_model=AppointmentOut)
def update_visit(appointment_id: int, data: AppointmentUpdate, db: Session = Depends(get_db), user: User = Depends(current_user)):
    item = db.scalar(
        select(VisitAppointment)
        .where(VisitAppointment.id == appointment_id)
        .with_for_update()
    )
    if not item:
        raise HTTPException(status_code=404, detail="Visit request not found")
    if user.id == item.owner_id:
        if data.status not in {"confirmed", "declined", "completed"}:
            raise HTTPException(status_code=403, detail="Owners may confirm, decline or complete visit requests")
        recipient = item.tenant_id
    elif user.id == item.tenant_id and data.status == "cancelled":
        recipient = item.owner_id
    else:
        raise HTTPException(status_code=403, detail="You cannot update this visit request")
    allowed_transitions = {
        "requested": {"confirmed", "declined", "cancelled"},
        "confirmed": {"cancelled", "completed"},
    }
    if data.status not in allowed_transitions.get(item.status, set()):
        raise HTTPException(
            status_code=409,
            detail=f"A visit request cannot move from {item.status} to {data.status}",
        )
    item.status = data.status
    item.updated_at = utcnow()
    listing = db.get(Listing, item.listing_id)
    create_notification(db, recipient, "visit_update", "Visit request updated", f"Visit for {listing.title if listing else 'a property'} is {data.status}.", {"appointment_id": item.id})
    db.commit()
    db.refresh(item)
    return item
