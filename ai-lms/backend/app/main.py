# ============================================
# FILE: main.py
# FOLDER: app
# PURPOSE:
# Configures FastAPI and connects feature routers.
#
# INPUT:
# Application configuration and feature routers.
#
# OUTPUT:
# FastAPI app served by Uvicorn.
#
# PROCESS:
# 1. Configure logging and create the app.
# 2. Configure CORS for the frontend.
# 3. Include each feature router.
# ============================================

import logging

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.authentication.router import router as authentication_router
from app.health.router import router as health_router
from app.configuration.read_allowed_origins import read_allowed_origins
from app.courses.router import router as courses_router
from app.enrollment.router import router as enrollment_router
from app.exams.router import router as exams_router
from app.lectures.router import router as lectures_router

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s: %(message)s",
)

app = FastAPI(
    title="AI-LMS Backend API",
    description="Backend for AI-Powered Learning Management System",
    version="1.0.0"
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=read_allowed_origins(),
    allow_origin_regex=r"^http://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(authentication_router)

app.include_router(courses_router)
app.include_router(enrollment_router)

app.include_router(lectures_router)
app.include_router(exams_router)


app.include_router(health_router)
