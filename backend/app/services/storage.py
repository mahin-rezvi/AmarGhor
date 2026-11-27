from pathlib import Path
from uuid import uuid4
from urllib.parse import quote

import boto3
from fastapi import HTTPException
from botocore.exceptions import BotoCoreError, ClientError

from app.config import settings

ALLOWED_EXTENSIONS = {"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp", "video/mp4": ".mp4"}


def _client():
    if not settings.s3_is_configured:
        raise HTTPException(status_code=503, detail="Property image storage is not configured")
    return boto3.client(
        "s3",
        endpoint_url=settings.s3_endpoint_url,
        region_name=settings.s3_region,
        aws_access_key_id=settings.s3_access_key_id,
        aws_secret_access_key=settings.s3_secret_access_key,
    )


def sign_upload(filename: str, content_type: str, size_bytes: int, purpose: str = "property") -> dict:
    extension = ALLOWED_EXTENSIONS.get(content_type)
    max_size = 100_000_000 if content_type == "video/mp4" else 20_000_000
    if extension is None or size_bytes > max_size:
        raise HTTPException(status_code=422, detail="Unsupported file type or size")
    safe_name = Path(filename).name.replace(" ", "_")[:100]
    prefix = "avatars" if purpose == "avatar" else "properties"
    key = f"{prefix}/{uuid4()}{extension}"
    client = _client()
    upload_url = client.generate_presigned_url(
        "put_object",
        Params={"Bucket": settings.s3_bucket, "Key": key, "ContentType": content_type, "Metadata": {"original-name": safe_name}},
        ExpiresIn=300,
    )
    public_url = f"{settings.s3_public_base_url.rstrip('/')}/{quote(key)}"
    return {"upload_url": upload_url, "public_url": public_url, "storage_key": key, "method": "PUT", "headers": {"Content-Type": content_type}}


def verify_uploaded_object(storage_key: str, purpose: str, media_type: str | None = None) -> dict:
    prefix = "avatars/" if purpose == "avatar" else "properties/"
    if not storage_key.startswith(prefix) or ".." in storage_key:
        raise HTTPException(status_code=422, detail="Invalid storage key")
    try:
        result = _client().head_object(Bucket=settings.s3_bucket, Key=storage_key)
    except (BotoCoreError, ClientError):
        raise HTTPException(status_code=404, detail="Uploaded file was not found")
    content_type = result.get("ContentType", "")
    expected = "video/" if media_type == "video" else "image/"
    if not content_type.startswith(expected):
        raise HTTPException(status_code=422, detail="Uploaded file type does not match")
    limit = 100_000_000 if media_type == "video" else 20_000_000
    if result.get("ContentLength", 0) > limit:
        raise HTTPException(status_code=413, detail="Uploaded file exceeds the size limit")
    return {"url": f"{settings.s3_public_base_url.rstrip('/')}/{quote(storage_key)}", "content_type": content_type, "size_bytes": result.get("ContentLength", 0)}
