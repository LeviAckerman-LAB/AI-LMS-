# ============================================
# FILE: health_check.py
# FOLDER: app/health
#
# PURPOSE:
# Reports API health and Supabase connectivity.
#
# INPUT:
# GET /health with no parameters.
#
# PROCESS:
# Step 1: Check the Supabase connection.
# Step 2: Log failures and return HTTP 503 when disconnected.
# Step 3: Return a healthy response when connected.
#
# OUTPUT:
# Healthy response or HTTP 503 with a failure reason.
# ============================================

import logging

from fastapi import APIRouter
from fastapi.responses import JSONResponse

from app.configuration.check_supabase_connection import (
    check_supabase_connection,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/health")
def health_check():
    # Step 1: Check the Supabase connection.
    database_status = check_supabase_connection()
    is_connected = database_status["connected"]
    failure_reason = database_status["reason"]

    # Step 2: Return a healthy response when connected, or log failures and return HTTP 503.
    if is_connected:
        return {
            "status": "healthy",
            "service": "AI-LMS Backend",
            "database": "connected",
            "reason": failure_reason,
        }
    else:
        logger.warning(
            "Health check failed: database unavailable (%s)",
            failure_reason,
        )
        return JSONResponse(
            status_code=503,
            content={
                "status": "unhealthy",
                "service": "AI-LMS Backend",
                "database": "disconnected",
                "reason": failure_reason,
            },
        )
