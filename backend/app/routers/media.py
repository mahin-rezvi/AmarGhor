from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.database import get_db
from app.dependencies import current_user
from app.models import User
from app.schemas import MediaSignInput, MediaSignOut, UserOut
from app.routers.auth import _user_out
from app.services.storage import sign_upload, verify_uploaded_object

router = APIRouter(prefix="/media", tags=["media storage"])


@router.post("/sign-upload", response_model=MediaSignOut)
def create_upload_url(data: MediaSignInput, _: User = Depends(current_user)):
    return sign_upload(data.filename, data.content_type, data.size_bytes, data.purpose)


@router.post("/avatar", response_model=UserOut)
def set_avatar(storage_key: str, db: Session = Depends(get_db), user: User = Depends(current_user)):
    uploaded = verify_uploaded_object(storage_key, "avatar", "image")
    user.profile_picture_url = uploaded["url"]
    db.commit()
    db.refresh(user)
    return _user_out(db, user)
