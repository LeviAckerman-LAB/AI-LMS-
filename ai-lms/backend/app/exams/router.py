# ============================================
# FILE: router.py
# FOLDER: app/exams
# PURPOSE:
# Collects exam endpoint routers.
#
# INPUT:
# Individual endpoint routers.
#
# OUTPUT:
# Combined exam router.
#
# PROCESS:
# 1. Import endpoint routers.
# 2. Include them in the feature router.
# ============================================

from fastapi import APIRouter

from app.exams.generate_exam.generate_exam import (
    router as generate_exam_router,
)
from app.exams.extract_lecture_text import (
    router as extract_lecture_text_router,
)
from app.exams.list_course_exams import router as list_course_exams_router
from app.exams.upload_assessment import router as upload_assessment_router
from app.exams.download_assessment import router as download_assessment_router
from app.exams.get_exam import router as get_exam_router
from app.exams.get_exam_questions import router as get_exam_questions_router
from app.exams.update_exam_status import router as update_exam_status_router
from app.exams.update_assessment_schedule import (
    router as update_assessment_schedule_router,
)
from app.exams.delete_exam import router as delete_exam_router
from app.exams.start_exam_attempt import router as start_exam_attempt_router
from app.exams.save_exam_answers import router as save_exam_answers_router
from app.exams.submit_exam_attempt import router as submit_exam_attempt_router
from app.exams.submit_attempt_file import router as submit_attempt_file_router
from app.exams.grade_attempt import router as grade_attempt_router
from app.exams.download_attempt_submission import (
    router as download_attempt_submission_router,
)
from app.exams.get_attempt_result import router as get_attempt_result_router
from app.exams.list_exam_results import router as list_exam_results_router
from app.exams.list_my_results import router as list_my_results_router

router = APIRouter()
router.include_router(extract_lecture_text_router)
router.include_router(generate_exam_router)
router.include_router(list_course_exams_router)
router.include_router(upload_assessment_router)
router.include_router(download_assessment_router)
router.include_router(get_exam_router)
router.include_router(get_exam_questions_router)
router.include_router(update_exam_status_router)
router.include_router(update_assessment_schedule_router)
router.include_router(delete_exam_router)
router.include_router(start_exam_attempt_router)
router.include_router(save_exam_answers_router)
router.include_router(submit_exam_attempt_router)
router.include_router(submit_attempt_file_router)
router.include_router(grade_attempt_router)
router.include_router(download_attempt_submission_router)
router.include_router(get_attempt_result_router)
router.include_router(list_exam_results_router)
router.include_router(list_my_results_router)
