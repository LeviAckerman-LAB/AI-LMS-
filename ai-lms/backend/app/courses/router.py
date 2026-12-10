# ============================================
# FILE: router.py
# FOLDER: app/courses
# PURPOSE:
# Collects the course endpoint routers.
#
# INPUT:
# Endpoint routers.
#
# OUTPUT:
# Combined course router.
#
# PROCESS:
# 1. Import endpoint routers.
# 2. Include them in the feature router.
# ============================================

from fastapi import APIRouter

from app.courses.list_courses import router as list_courses_router
from app.courses.list_my_courses import router as list_my_courses_router
from app.courses.create_course import router as create_course_router
from app.courses.get_course import router as get_course_router
from app.courses.update_course import router as update_course_router
from app.courses.delete_course import router as delete_course_router

router = APIRouter()
router.include_router(list_courses_router)
router.include_router(list_my_courses_router)
router.include_router(create_course_router)
router.include_router(get_course_router)
router.include_router(update_course_router)
router.include_router(delete_course_router)
