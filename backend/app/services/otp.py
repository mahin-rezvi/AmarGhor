import secrets

import httpx
from fastapi import HTTPException

from app.config import settings


def generate_code() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


async def send_sms(destination: str, message: str) -> str | None:
    """Send via Twilio when configured; return a development code only in explicit dev mode."""
    if settings.sms_provider == "twilio" and settings.twilio_is_configured:
        payload = {"To": destination, "Body": message}
        if settings.twilio_messaging_service_sid:
            payload["MessagingServiceSid"] = settings.twilio_messaging_service_sid
        else:
            payload["From"] = settings.twilio_from_number or ""
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.post(
                f"https://api.twilio.com/2010-04-01/Accounts/{settings.twilio_account_sid}/Messages.json",
                data=payload,
                auth=(settings.twilio_account_sid or "", settings.twilio_auth_token or ""),
            )
        if response.is_error:
            raise HTTPException(status_code=502, detail="The SMS provider could not send your code")
        return None
    if settings.app_env.lower() != "production" and settings.dev_otp_mode:
        return message.rsplit(" ", 1)[-1]
    raise HTTPException(
        status_code=503,
        detail="OTP delivery is unavailable. Configure Twilio or explicitly enable development OTP mode.",
    )
