# ============================================
# FILE: home.py
# FOLDER: app/health
#
# PURPOSE:
# Returns the API welcome message.
#
# INPUT:
# GET / with no parameters.
#
# PROCESS:
# Step 1: Return the welcome dictionary.
#
# OUTPUT:
# Welcome message and running status.
# ============================================

from fastapi import APIRouter

router = APIRouter()


@router.get("/")
def home():
    # Step 1: Return the welcome dictionary.
    welcome_response = {
        "message": "Welcome to AI-LMS API",
        "status": "running"
    }
    return welcome_response
