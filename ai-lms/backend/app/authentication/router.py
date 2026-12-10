# ============================================
# FILE: router.py
# FOLDER: app/authentication
#
# PURPOSE:
# Collects all authentication endpoint routers into one router.
#
# INPUT:
# No function input. FastAPI imports this router.
#
# OUTPUT:
# Provides one router with register, login, logout, forgot/reset password,
# and me routes.
#
# PROCESS:
# 1. Import each endpoint router.
# 2. Create one empty router.
# 3. Include each endpoint router.
# ============================================

from fastapi import APIRouter

from app.authentication.forgot_password import (
    router as forgot_password_router,
)
from app.authentication.get_my_profile import (
    router as get_my_profile_router,
)
from app.authentication.login_user import router as login_user_router
from app.authentication.logout_user import router as logout_user_router
from app.authentication.register_student import (
    router as register_student_router,
)
from app.authentication.reset_password import (
    router as reset_password_router,
)

router = APIRouter()

router.include_router(register_student_router)
router.include_router(login_user_router)
router.include_router(logout_user_router)
router.include_router(forgot_password_router)
router.include_router(reset_password_router)
router.include_router(get_my_profile_router)
