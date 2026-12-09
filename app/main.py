import logging
import os
from datetime import datetime, timezone

from fastapi import FastAPI, HTTPException

logging.basicConfig(
    level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s"
)
logger = logging.getLogger("secure-api")

APP_VERSION = os.getenv("APP_VERSION", "dev")
APP_ENV = os.getenv("APP_ENV", "local")

# Game-day switch: when true, the main endpoint returns HTTP 500 so the alerting,
# diagnosis and rollback can be practised. /health is left alone on purpose.
FAULT_INJECTION = os.getenv("FAULT_INJECTION", "false").lower() == "true"

app = FastAPI(title="secure-azure-pipeline", version=APP_VERSION)


@app.get("/")
def root() -> dict:
    if FAULT_INJECTION:
        logger.error("Fault injection is on: returning HTTP 500 from /")
        raise HTTPException(status_code=500, detail="Fault injection is on (drill)")
    return {
        "service": "secure-azure-pipeline",
        "version": APP_VERSION,
        "environment": APP_ENV,
        "docs": "/docs",
    }


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "time": datetime.now(timezone.utc).isoformat()}
