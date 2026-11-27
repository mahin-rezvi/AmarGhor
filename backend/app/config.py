from pathlib import Path

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "AmarGhor API"
    app_env: str = "development"
    database_url: str = "sqlite:///./amargor.db"
    jwt_secret: str = "local-development-secret-change-before-deploy"
    access_token_minutes: int = 15
    refresh_token_days: int = 30
    cors_origins: str = "http://localhost:3000,http://localhost:8080,http://localhost:8000"
    dev_otp_mode: bool = False
    sms_provider: str = "development"
    twilio_account_sid: str | None = None
    twilio_auth_token: str | None = None
    twilio_messaging_service_sid: str | None = None
    twilio_from_number: str | None = None
    s3_endpoint_url: str | None = None
    s3_region: str = "ap-southeast-1"
    s3_bucket: str | None = None
    s3_access_key_id: str | None = None
    s3_secret_access_key: str | None = None
    s3_public_base_url: str | None = None
    google_maps_api_key: str | None = None
    google_oauth_client_id: str | None = None
    firebase_service_account_json: str | None = None

    model_config = SettingsConfigDict(env_file=(".env", "../.env"), extra="ignore")

    @model_validator(mode="after")
    def check_production_secret(self):
        if self.app_env.lower() == "production":
            if self.jwt_secret == "local-development-secret-change-before-deploy":
                raise ValueError("Set a unique JWT_SECRET before running in production")
            if self.dev_otp_mode:
                raise ValueError("Development OTP mode cannot be enabled in production")
        return self

    @property
    def allowed_origins(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]

    @property
    def twilio_is_configured(self) -> bool:
        return all((self.twilio_account_sid, self.twilio_auth_token)) and bool(
            self.twilio_messaging_service_sid or self.twilio_from_number
        )

    @property
    def s3_is_configured(self) -> bool:
        return all((self.s3_bucket, self.s3_access_key_id, self.s3_secret_access_key, self.s3_public_base_url))


settings = Settings()
