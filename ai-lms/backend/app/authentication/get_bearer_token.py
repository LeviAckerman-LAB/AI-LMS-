# ============================================
# FILE: get_bearer_token.py
# FOLDER: app/authentication
#
# PURPOSE:
# Reads the Bearer token from the Authorization header.
#
# INPUT:
# HTTP authorization credentials supplied by FastAPI Security.
#
# PROCESS:
# Step 1: Check whether authorization information was provided.
# Step 2: Check whether the scheme is Bearer.
# Step 3: Return the token string.
#
# OUTPUT:
# Returns the token string, or raises HTTP 401.
# ============================================

from fastapi import HTTPException, Security, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

bearer_scheme = HTTPBearer(auto_error=False)


def get_bearer_token(
    credentials: HTTPAuthorizationCredentials | None = Security(bearer_scheme),
) -> str:
    # Step 1: Is authorization information missing?
    if credentials is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing or invalid Authorization header",
            headers={"WWW-Authenticate": "Bearer"},
        )

    else:
        authorization_type = credentials.scheme.lower()

        # Step 2: Only Bearer authorization is accepted.
        if authorization_type != "bearer":
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Missing or invalid Authorization header",
                headers={"WWW-Authenticate": "Bearer"},
            )

        else:
            # Step 3: Return the token string.
            access_token = credentials.credentials
            return access_token
