# ============================================
# FILE: router.py
# FOLDER: app/enrollment
# PURPOSE:
# Collects enrollment endpoint routers.
#
# INPUT:
# Individual endpoint routers.
#
# OUTPUT:
# Combined enrollment router.
#
# PROCESS:
# 1. Import endpoint routers.
# 2. Include them in the feature router.
# ============================================

from fastapi import APIRouter

from app.enrollment.enroll_student import router as enroll_student_router
from app.enrollment.list_enrolled_students import (
    router as list_enrolled_students_router,
)
from app.enrollment.create_enrollment_code import (
    router as create_enrollment_code_router,
)
from app.enrollment.get_enrollment_code_status import (
    router as get_enrollment_code_status_router,
)
from app.enrollment.update_enrollment_code import (
    router as update_enrollment_code_router,
)
from app.enrollment.join_course_by_code import (
    router as join_course_by_code_router,
)

router = APIRouter()
router.include_router(enroll_student_router)
router.include_router(list_enrolled_students_router)
router.include_router(create_enrollment_code_router)
router.include_router(get_enrollment_code_status_router)
router.include_router(update_enrollment_code_router)
router.include_router(join_course_by_code_router)
