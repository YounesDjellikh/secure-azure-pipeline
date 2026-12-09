import os
from datetime import datetime, timezone

from fastapi import FastAPI

APP_VERSION = os.getenv("APP_VERSION", "dev")
APP_ENV = os.getenv("APP_ENV", "local")
app = FastAPI(title="secure-azure-pipeline", version=APP_VERSION)


@app.get("/")
def root() -> dict:
    return {
        "service": "secure-azure-pipeline",
        "version": APP_VERSION,
        "environment": APP_ENV,
        "docs": "/docs",
    }


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "time": datetime.now(timezone.utc).isoformat()}
