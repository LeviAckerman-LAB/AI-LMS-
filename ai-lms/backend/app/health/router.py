# ============================================
# FILE: router.py
# FOLDER: app/health
# PURPOSE:
# Collects welcome and health endpoint routers.
#
# INPUT:
# Individual endpoint routers.
#
# OUTPUT:
# Combined health router.
#
# PROCESS:
# 1. Import endpoint routers.
# 2. Include them in the feature router.
# ============================================

from fastapi import APIRouter

from app.health.home import router as home_router
from app.health.health_check import router as health_check_router

router = APIRouter()
router.include_router(home_router)
router.include_router(health_check_router)
