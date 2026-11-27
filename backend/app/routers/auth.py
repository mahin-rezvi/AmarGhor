import hashlib
import hmac
import re
import secrets
from datetime import timedelta, timezone
from uuid import uuid4

from google.auth.exceptions import GoogleAuthError, TransportError
from google.auth.transport.requests import Request as GoogleRequest
from google.oauth2 import id_token as google_id_token
from fastapi import APIRouter, Depends, HTTPException, Request, Response, status
from sqlalchemy import delete, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.dependencies import admin_user, current_user
from app.models import AuthSession, OtpChallenge, User, user_roles, utcnow
from app.schemas import (
    AuthOut,
    GoogleAuthInput,
    LoginInput,
    OtpSentOut,
    OtpSendInput,
    OtpVerifyInput,
    PasswordChange,
    PasswordResetInput,
    ProfileUpdate,
    RefreshInput,
    RegisterInput,
    RoleAddInput,
    RoleSwitchInput,
    SessionOut,
    UserOut,
)
from app.security import (
    create_access_token,
    create_refresh_token,
    create_session_id,
    hash_password,
    hash_token,
    verify_password,
)
from app.services.otp import generate_code, send_sms
from app.services.rate_limit import enforce_limit

router = APIRouter(prefix="/auth", tags=["authentication"])
REFRESH_COOKIE = "amargor_refresh"
REFRESH_PATH = "/api/v1/auth"
OTP_TTL = timedelta(minutes=5)
OTP_RESEND = timedelta(seconds=60)
OTP_MAX_ATTEMPTS = 5


def _as_utc(value):
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value


def normalize_bd_phone(phone: str) -> str:
    digits = re.sub(r"\D", "", phone)
    if digits.startswith("00880"):
        digits = digits[2:]
    if digits.startswith("880"):
        digits = digits[3:]
    if digits.startswith("0"):
        digits = digits[1:]
    if len(digits) != 10 or not digits.startswith("1"):
        raise HTTPException(status_code=422, detail="Enter a valid Bangladesh mobile number")
    return "+880" + digits


def _is_browser(request: Request) -> bool:
    return bool(request.headers.get("origin") or request.headers.get("sec-fetch-mode"))


def _set_refresh_cookie(response: Response, token: str) -> None:
    response.set_cookie(
        REFRESH_COOKIE,
        token,
        max_age=settings.refresh_token_days * 24 * 60 * 60,
        httponly=True,
        secure=settings.app_env.lower() == "production",
        samesite="lax",
        path=REFRESH_PATH,
    )


def _clear_refresh_cookie(response: Response) -> None:
    response.delete_cookie(REFRESH_COOKIE, path=REFRESH_PATH, httponly=True, secure=settings.app_env.lower() == "production", samesite="lax")


def _user_out(db: Session, user: User) -> UserOut:
    roles = db.scalars(select(user_roles.c.role).where(user_roles.c.user_id == user.id)).all()
    return UserOut(
        id=user.id,
        full_name=user.full_name,
        phone=user.phone,
        email=user.email,
        role=user.role,
        roles=roles or [user.role],
        profile_picture_url=user.profile_picture_url,
        phone_verified=user.phone_verified,
        email_verified=user.email_verified,
        identity_verified=user.identity_verified,
        is_active=user.is_active,
        preferred_language=user.preferred_language,
        notification_preferences=user.notification_preferences or {},
        created_at=user.created_at,
    )


def _issue_session(db: Session, user: User, request: Request, response: Response) -> AuthOut:
    now = utcnow()
    active_sessions = db.scalars(
        select(AuthSession).where(
            AuthSession.user_id == user.id,
            AuthSession.revoked_at.is_(None),
            AuthSession.expires_at > now,
        ).order_by(AuthSession.created_at.desc())
    ).all()
    for old in active_sessions[9:]:
        old.revoked_at = now

    session_id = create_session_id()
    refresh_token = create_refresh_token()
    session = AuthSession(
        id=session_id,
        user_id=user.id,
        family_id=str(uuid4()),
        refresh_token_hash=hash_token(refresh_token),
        created_at=now,
        expires_at=now + timedelta(days=settings.refresh_token_days),
        user_agent=request.headers.get("user-agent", "")[:500] or None,
    )
    db.add(session)
    db.commit()
    if _is_browser(request):
        _set_refresh_cookie(response, refresh_token)
        refresh_for_body = None
    else:
        refresh_for_body = refresh_token
    return AuthOut(
        access_token=create_access_token(user.id, session_id),
        refresh_token=refresh_for_body,
        user=_user_out(db, user),
    )


def _otp_hash(destination: str, purpose: str, code: str) -> str:
    value = f"{destination}:{purpose}:{code}".encode()
    return hmac.new(settings.jwt_secret.encode(), value, hashlib.sha256).hexdigest()


def _verify_google_id_token(token: str) -> dict:
    if not settings.google_oauth_client_id:
        raise HTTPException(
            status_code=503, detail="Google sign-in is not configured"
        )
    try:
        return google_id_token.verify_oauth2_token(
            token,
            GoogleRequest(),
            audience=settings.google_oauth_client_id,
        )
    except TransportError:
        raise HTTPException(
            status_code=503,
            detail="Google sign-in verification is temporarily unavailable",
        )
    except (ValueError, GoogleAuthError):
        raise HTTPException(status_code=401, detail="Google ID token is invalid")


async def _send_otp(db: Session, phone: str, purpose: str) -> tuple[bool, str | None]:
    now = utcnow()
    last = db.scalar(
        select(OtpChallenge).where(
            OtpChallenge.destination == phone,
            OtpChallenge.purpose == purpose,
            OtpChallenge.used_at.is_(None),
        ).order_by(OtpChallenge.created_at.desc())
    )
    if last and _as_utc(last.resend_after) > now:
        raise HTTPException(status_code=429, detail="Please wait before requesting another code")
    code = generate_code()
    challenge = OtpChallenge(
        destination=phone,
        purpose=purpose,
        code_hash=_otp_hash(phone, purpose, code),
        created_at=now,
        expires_at=now + OTP_TTL,
        resend_after=now + OTP_RESEND,
    )
    db.add(challenge)
    try:
        dev_code = await send_sms(phone, f"AmarGhor verification code: {code}")
    except Exception:
        db.rollback()
        raise
    db.commit()
    return dev_code is not None, dev_code


def _consume_otp(db: Session, phone: str, purpose: str, code: str) -> OtpChallenge:
    challenge = db.scalar(
        select(OtpChallenge).where(
            OtpChallenge.destination == phone,
            OtpChallenge.purpose == purpose,
            OtpChallenge.used_at.is_(None),
        ).order_by(OtpChallenge.created_at.desc())
    )
    now = utcnow()
    if not challenge or _as_utc(challenge.expires_at) <= now:
        raise HTTPException(status_code=400, detail="Code is invalid or expired")
    if challenge.attempts >= OTP_MAX_ATTEMPTS:
        raise HTTPException(status_code=429, detail="Too many code attempts; request a new code")
    challenge.attempts += 1
    if not hmac.compare_digest(challenge.code_hash, _otp_hash(phone, purpose, code)):
        db.commit()
        raise HTTPException(status_code=400, detail="Code is invalid or expired")
    challenge.used_at = now
    db.flush()
    return challenge


@router.post("/register", response_model=AuthOut, status_code=status.HTTP_201_CREATED)
def register(data: RegisterInput, request: Request, response: Response, db: Session = Depends(get_db)):
    phone = normalize_bd_phone(data.phone)
    enforce_limit(db, request, action="register", identity=phone, limit=5, seconds=3600)
    email = str(data.email).lower() if data.email else None
    conditions = [User.phone == phone]
    if email:
        conditions.append(User.email == email)
    if db.scalar(select(User.id).where(or_(*conditions))):
        raise HTTPException(status_code=409, detail="An account already uses that phone or email")
    user = User(
        full_name=data.full_name.strip(),
        phone=phone,
        email=email,
        password_hash=hash_password(data.password),
        role=data.role,
        preferred_language=data.preferred_language,
        notification_preferences={"email": True, "push": True, "visits": True, "messages": True},
    )
    db.add(user)
    try:
        db.flush()
        db.execute(user_roles.insert().values(user_id=user.id, role=data.role))
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="An account already uses that phone or email")
    db.refresh(user)
    return _issue_session(db, user, request, response)


@router.post("/login", response_model=AuthOut)
def login(data: LoginInput, request: Request, response: Response, db: Session = Depends(get_db)):
    identifier = data.identifier.strip()
    enforce_limit(db, request, action="login", identity=identifier, limit=8, seconds=900)
    if "@" in identifier:
        user = db.scalar(select(User).where(User.email == identifier.lower()))
    else:
        try:
            user = db.scalar(select(User).where(User.phone == normalize_bd_phone(identifier)))
        except HTTPException:
            user = None
    if not user or not user.is_active or not verify_password(data.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Phone/email or password is incorrect")
    return _issue_session(db, user, request, response)


@router.post("/google", response_model=AuthOut)
def google_auth(
    data: GoogleAuthInput,
    request: Request,
    response: Response,
    db: Session = Depends(get_db),
):
    token_fingerprint = hashlib.sha256(data.id_token.encode()).hexdigest()
    enforce_limit(
        db, request, action="google_auth", identity=token_fingerprint, limit=8, seconds=900
    )
    claims = _verify_google_id_token(data.id_token)
    subject = claims.get("sub")
    email = claims.get("email")
    if (
        not isinstance(subject, str)
        or not subject
        or not isinstance(email, str)
        or not email
        or claims.get("email_verified") is not True
    ):
        raise HTTPException(
            status_code=401, detail="Google account must have a verified email"
        )
    email = email.strip().lower()
    user = db.scalar(select(User).where(User.google_sub == subject))
    email_user = db.scalar(select(User).where(User.email == email))
    if user and email_user and user.id != email_user.id:
        raise HTTPException(status_code=409, detail="Google account is linked to another user")
    user = user or email_user

    if user:
        if not user.is_active:
            raise HTTPException(status_code=403, detail="Account is unavailable")
        if user.google_sub and user.google_sub != subject:
            raise HTTPException(
                status_code=409,
                detail="This email is already linked to a different Google account",
            )
        user.google_sub = subject
        user.email = email
        user.email_verified = True
        if not user.profile_picture_url and isinstance(claims.get("picture"), str):
            picture = claims["picture"]
            user.profile_picture_url = picture if picture.startswith("https://") else None
    else:
        if not data.phone:
            raise HTTPException(
                status_code=428,
                detail={
                    "code": "phone_required",
                    "message": "A Bangladesh mobile number is required to create an account",
                },
            )
        phone = normalize_bd_phone(data.phone)
        if db.scalar(select(User.id).where(User.phone == phone)):
            raise HTTPException(
                status_code=409,
                detail="That phone number is already used by another account",
            )
        name = claims.get("name")
        if not isinstance(name, str) or not name.strip():
            name = email.partition("@")[0]
        picture = claims.get("picture")
        user = User(
            full_name=name.strip()[:120],
            phone=phone,
            email=email,
            google_sub=subject,
            password_hash=hash_password(secrets.token_urlsafe(32)),
            role=data.role,
            profile_picture_url=(
                picture
                if isinstance(picture, str) and picture.startswith("https://")
                else None
            ),
            email_verified=True,
            preferred_language=data.preferred_language,
            notification_preferences={
                "email": True,
                "push": True,
                "visits": True,
                "messages": True,
            },
        )
        db.add(user)
        try:
            db.flush()
            db.execute(user_roles.insert().values(user_id=user.id, role=data.role))
        except IntegrityError:
            db.rollback()
            raise HTTPException(
                status_code=409, detail="An account already uses that phone or email"
            )
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=409, detail="An account already uses that phone or email"
        )
    db.refresh(user)
    return _issue_session(db, user, request, response)


@router.post("/refresh", response_model=AuthOut)
def refresh(data: RefreshInput, request: Request, response: Response, db: Session = Depends(get_db)):
    token = request.cookies.get(REFRESH_COOKIE) or data.refresh_token
    if not token:
        raise HTTPException(status_code=401, detail="Refresh token is required")
    session = db.scalar(
        select(AuthSession)
        .where(AuthSession.refresh_token_hash == hash_token(token))
        .with_for_update()
    )
    if not session:
        raise HTTPException(status_code=401, detail="Refresh token is invalid")
    now = utcnow()
    if session.revoked_at is not None:
        db.execute(
            AuthSession.__table__.update()
            .where(AuthSession.family_id == session.family_id, AuthSession.revoked_at.is_(None))
            .values(revoked_at=now)
        )
        db.commit()
        raise HTTPException(status_code=401, detail="Refresh token reuse detected; sign in again")
    if _as_utc(session.expires_at) <= now:
        session.revoked_at = now
        db.commit()
        raise HTTPException(status_code=401, detail="Refresh token expired")
    user = db.get(User, session.user_id)
    if not user or not user.is_active:
        session.revoked_at = now
        db.commit()
        raise HTTPException(status_code=401, detail="Account is unavailable")
    replacement_token = create_refresh_token()
    replacement_id = create_session_id()
    replacement = AuthSession(
        id=replacement_id,
        user_id=user.id,
        family_id=session.family_id,
        refresh_token_hash=hash_token(replacement_token),
        created_at=now,
        expires_at=now + timedelta(days=settings.refresh_token_days),
        user_agent=request.headers.get("user-agent", "")[:500] or None,
    )
    session.revoked_at = now
    session.replaced_by_id = replacement_id
    db.add(replacement)
    db.commit()
    if _is_browser(request):
        _set_refresh_cookie(response, replacement_token)
        refresh_for_body = None
    else:
        refresh_for_body = replacement_token
    return AuthOut(access_token=create_access_token(user.id, replacement_id), refresh_token=refresh_for_body, user=_user_out(db, user))


@router.post("/logout", status_code=204)
def logout(data: RefreshInput, request: Request, response: Response, db: Session = Depends(get_db)):
    token = request.cookies.get(REFRESH_COOKIE) or data.refresh_token
    if token:
        session = db.scalar(select(AuthSession).where(AuthSession.refresh_token_hash == hash_token(token)))
        if session and session.revoked_at is None:
            session.revoked_at = utcnow()
            db.commit()
    _clear_refresh_cookie(response)


@router.post("/logout-all", status_code=204)
def logout_all(response: Response, db: Session = Depends(get_db), user: User = Depends(current_user)):
    db.execute(
        AuthSession.__table__.update()
        .where(AuthSession.user_id == user.id, AuthSession.revoked_at.is_(None))
        .values(revoked_at=utcnow())
    )
    db.commit()
    _clear_refresh_cookie(response)


@router.get("/sessions", response_model=list[SessionOut])
def list_sessions(db: Session = Depends(get_db), user: User = Depends(current_user)):
    rows = db.scalars(select(AuthSession).where(AuthSession.user_id == user.id).order_by(AuthSession.created_at.desc())).all()
    return [SessionOut(id=row.id, created_at=row.created_at, expires_at=row.expires_at, revoked_at=row.revoked_at, user_agent=row.user_agent) for row in rows]


@router.delete("/sessions/{session_id}", status_code=204)
def revoke_session(session_id: str, db: Session = Depends(get_db), user: User = Depends(current_user)):
    session = db.scalar(select(AuthSession).where(AuthSession.id == session_id, AuthSession.user_id == user.id))
    if not session:
        raise HTTPException(status_code=404, detail="Session not found")
    session.revoked_at = utcnow()
    db.commit()


@router.get("/me", response_model=UserOut)
def me(db: Session = Depends(get_db), user: User = Depends(current_user)):
    return _user_out(db, user)


@router.patch("/me", response_model=UserOut)
def update_profile(data: ProfileUpdate, db: Session = Depends(get_db), user: User = Depends(current_user)):
    values = data.model_dump(exclude_unset=True)
    email_changed = "email" in values and values["email"] != user.email
    if "email" in values and values["email"] is not None:
        values["email"] = str(values["email"]).lower()
        other = db.scalar(select(User.id).where(User.email == values["email"], User.id != user.id))
        if other:
            raise HTTPException(status_code=409, detail="That email is already used by another account")
    for key, value in values.items():
        setattr(user, key, value)
    if email_changed:
        user.email_verified = False
    db.commit()
    db.refresh(user)
    return _user_out(db, user)


@router.post("/active-role", response_model=UserOut)
def switch_role(data: RoleSwitchInput, db: Session = Depends(get_db), user: User = Depends(current_user)):
    allowed = db.scalar(select(user_roles.c.role).where(user_roles.c.user_id == user.id, user_roles.c.role == data.role))
    if not allowed:
        raise HTTPException(status_code=403, detail="This role is not attached to your account")
    user.role = data.role
    db.commit()
    db.refresh(user)
    return _user_out(db, user)


@router.post("/roles", response_model=UserOut)
def add_role(data: RoleAddInput, db: Session = Depends(get_db), user: User = Depends(current_user)):
    existing = db.scalar(select(user_roles.c.role).where(user_roles.c.user_id == user.id, user_roles.c.role == data.role))
    if not existing:
        db.execute(user_roles.insert().values(user_id=user.id, role=data.role))
        if data.role == "landlord" and user.role == "tenant":
            user.role = "landlord"
        db.commit()
        db.refresh(user)
    return _user_out(db, user)


@router.post("/password/change", response_model=AuthOut)
def change_password(data: PasswordChange, request: Request, response: Response, db: Session = Depends(get_db), user: User = Depends(current_user)):
    if not verify_password(data.current_password, user.password_hash):
        raise HTTPException(status_code=400, detail="Current password is incorrect")
    user.password_hash = hash_password(data.new_password)
    db.execute(
        AuthSession.__table__.update()
        .where(AuthSession.user_id == user.id, AuthSession.revoked_at.is_(None))
        .values(revoked_at=utcnow())
    )
    db.commit()
    return _issue_session(db, user, request, response)


@router.post("/otp/send", response_model=OtpSentOut)
async def send_verification_otp(data: OtpSendInput, request: Request, db: Session = Depends(get_db), user: User = Depends(current_user)):
    phone = normalize_bd_phone(data.phone)
    if phone != user.phone:
        raise HTTPException(status_code=403, detail="You can only verify the phone on your account")
    if user.phone_verified:
        return OtpSentOut(message="This phone number is already verified")
    enforce_limit(db, request, action="otp_send", identity=phone, limit=3, seconds=900)
    dev, code = await _send_otp(db, phone, "phone_verification")
    return OtpSentOut(message="Verification code sent", development_mode=dev, development_code=code)


@router.post("/otp/verify-phone", response_model=UserOut)
def verify_phone(data: OtpVerifyInput, db: Session = Depends(get_db), user: User = Depends(current_user)):
    if data.purpose != "phone_verification" or normalize_bd_phone(data.phone) != user.phone:
        raise HTTPException(status_code=400, detail="Phone verification request does not match this account")
    _consume_otp(db, user.phone, "phone_verification", data.code)
    user.phone_verified = True
    db.commit()
    db.refresh(user)
    return _user_out(db, user)


@router.post("/password/forgot", response_model=OtpSentOut)
async def forgot_password(data: OtpSendInput, request: Request, db: Session = Depends(get_db)):
    phone = normalize_bd_phone(data.phone)
    if data.purpose != "password_reset":
        raise HTTPException(status_code=422, detail="Password reset OTP purpose is required")
    enforce_limit(db, request, action="password_reset_send", identity=phone, limit=3, seconds=900)
    user = db.scalar(select(User).where(User.phone == phone, User.is_active.is_(True)))
    if not user:
        return OtpSentOut(message="If an account matches, a reset code has been sent")
    dev, code = await _send_otp(db, phone, "password_reset")
    return OtpSentOut(
        message="If an account matches, a reset code has been sent",
        development_mode=dev,
        development_code=code,
    )


@router.post("/password/reset", status_code=204)
def reset_password(data: PasswordResetInput, db: Session = Depends(get_db)):
    phone = normalize_bd_phone(data.phone)
    _consume_otp(db, phone, "password_reset", data.code)
    user = db.scalar(select(User).where(User.phone == phone, User.is_active.is_(True)))
    if not user:
        raise HTTPException(status_code=400, detail="Code is invalid or expired")
    user.password_hash = hash_password(data.new_password)
    db.execute(
        AuthSession.__table__.update()
        .where(AuthSession.user_id == user.id, AuthSession.revoked_at.is_(None))
        .values(revoked_at=utcnow())
    )
    db.commit()


@router.post("/admin/users/{user_id}/verify", response_model=UserOut)
def verify_user_identity(user_id: int, db: Session = Depends(get_db), _: User = Depends(admin_user)):
    user = db.get(User, user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    user.identity_verified = True
    db.commit()
    db.refresh(user)
    return _user_out(db, user)
