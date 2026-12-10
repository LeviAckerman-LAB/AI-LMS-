# ============================================
# FILE: get_supabase_client_for_user.py
#
# PURPOSE:
# Creates a Supabase client that carries the logged-in user's access token.
#
# INPUT:
# The user's access token as a string.
#
# PROCESS:
# Step 1: Read settings and create a separate client for this user.
# Step 2: Set the user's token for database requests.
# Step 3: Set the same token for Storage requests.
#
# OUTPUT:
# Returns a user client to get_current_user so access policies see the user.
# ============================================

from supabase import Client, create_client

from app.configuration.read_supabase_settings import (
    read_supabase_settings,
)


def get_supabase_client_for_user(access_token: str) -> Client:
    project_url, api_key = read_supabase_settings()
    client = create_client(project_url, api_key)
    # Database policies must see the logged-in user's identity.
    client.postgrest.auth(access_token)

    # Storage requests need the same user identity.
    client.options.headers["Authorization"] = f"Bearer {access_token}"
    return client
