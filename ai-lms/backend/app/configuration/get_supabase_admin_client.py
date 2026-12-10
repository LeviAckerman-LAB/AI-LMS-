# ============================================
# FILE: get_supabase_admin_client.py
#
# PURPOSE:
# Creates a Supabase client for server-only admin operations such as
# updating a password. It uses SUPABASE_SERVICE_KEY when available.
#
# INPUT:
# No function input. It reads SUPABASE_SERVICE_KEY from backend/.env.
#
# PROCESS:
# Step 1: Reuse an admin client when one already exists.
# Step 2: If no service key is configured, fall back to the shared client.
# Step 3: Otherwise create a client with the service key.
#
# OUTPUT:
# Returns a Supabase client that can call the Auth Admin API.
# ============================================

import logging
import os

from dotenv import load_dotenv
from supabase import Client, create_client

from app.configuration.get_supabase_client import get_supabase_client
from app.configuration.read_supabase_settings import (
    read_supabase_settings,
)

load_dotenv()

logger = logging.getLogger(__name__)

_admin_client: Client | None = None


def get_supabase_admin_client() -> Client:
    global _admin_client

    # Step 1: Reuse the admin client after the first creation.
    if _admin_client is not None:
        return _admin_client

    # Step 2: Fall back safely when no service key is configured.
    service_key = os.getenv("SUPABASE_SERVICE_KEY", "")
    service_key = service_key.strip()
    if service_key == "":
        logger.warning(
            "SUPABASE_SERVICE_KEY is not set. "
            "Falling back to SUPABASE_KEY for admin operations."
        )
        return get_supabase_client()

    # Step 3: Create a dedicated admin client with the service key.
    project_url, _public_key = read_supabase_settings()
    _admin_client = create_client(project_url, service_key)
    return _admin_client
