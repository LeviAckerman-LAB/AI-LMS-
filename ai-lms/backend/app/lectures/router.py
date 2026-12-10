# ============================================
# FILE: router.py
# FOLDER: app/lectures
# PURPOSE:
# Collects lecture endpoint routers.
#
# INPUT:
# Individual endpoint routers.
#
# OUTPUT:
# Combined lecture router.
#
# PROCESS:
# 1. Import endpoint routers.
# 2. Include them in the feature router.
# ============================================

from fastapi import APIRouter

from app.lectures.list_lectures import router as list_lectures_router
from app.lectures.create_lecture import router as create_lecture_router
from app.lectures.get_lecture import router as get_lecture_router
from app.lectures.update_lecture import router as update_lecture_router
from app.lectures.delete_lecture import router as delete_lecture_router
from app.lectures.download_lecture import router as download_lecture_router

router = APIRouter()
router.include_router(list_lectures_router)
router.include_router(create_lecture_router)
router.include_router(get_lecture_router)
router.include_router(update_lecture_router)
router.include_router(delete_lecture_router)
router.include_router(download_lecture_router)
