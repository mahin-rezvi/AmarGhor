from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text

from app.config import settings
from app.database import Base, engine
from app import models  # noqa: F401
from app.routers import auth, listings
from app.routers import engagement, media, notifications, profiles


@asynccontextmanager
async def lifespan(app: FastAPI):
    if settings.database_url.startswith("sqlite"):
        Base.metadata.create_all(bind=engine)
    else:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
    yield


app = FastAPI(title=settings.app_name, version="1.0.0", openapi_url="/api/v1/openapi.json", lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.allowed_origins,
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type", "X-Requested-With"],
)
app.include_router(auth.router, prefix="/api/v1")
app.include_router(listings.router, prefix="/api/v1")
app.include_router(media.router, prefix="/api/v1")
app.include_router(notifications.router, prefix="/api/v1")
app.include_router(profiles.router, prefix="/api/v1")
app.include_router(profiles.public_router, prefix="/api/v1")
app.include_router(engagement.router)


@app.get("/health")
def health():
    return {"status": "ok", "service": "AmarGhor API"}


@app.get("/health/ready")
def ready():
    with engine.connect() as connection:
        connection.execute(text("SELECT 1"))
    return {"status": "ready", "database": "connected"}
