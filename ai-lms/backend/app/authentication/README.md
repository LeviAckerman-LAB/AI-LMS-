# Authentication Feature

This folder handles account creation, login, logout, JWT checking, and roles.

## Files

| File | Purpose |
|---|---|
| `models.py` | Request and response models for authentication. |
| `router.py` | Collects all authentication routes. |
| `register_student.py` | `POST /auth/register` creates an account. |
| `login_user.py` | `POST /auth/login` returns access and refresh tokens. |
| `logout_user.py` | `POST /auth/logout` revokes the session. |
| `get_my_profile.py` | `GET /auth/me` returns the current profile. |
| `get_bearer_token.py` | Reads the Bearer token from the header. |
| `get_current_user.py` | Verifies the token with Supabase. |
| `get_current_profile.py` | Loads the profile row and role. |
| `require_teacher.py` | Blocks users who are not teachers. |
| `require_student.py` | Blocks users who are not students. |

## Execution order

### Registration

```text
POST /auth/register
  |
  v
register_student()
  |
  v
get_supabase_client()
  |
  v
Supabase sign_up(...)
  |
  v
returns RegisterResponse
```

### Login

```text
POST /auth/login
  |
  v
login_user()
  |
  v
get_supabase_client()
  |
  v
Supabase sign_in_with_password(...)
  |
  v
returns LoginResponse
```

### Protected request

```text
Authorization: Bearer <token>
  |
  v
get_bearer_token()
  |
  v
get_current_user()
  |
  +--> Supabase get_user(token)
  |
  +--> get_supabase_client_for_user(token)
  |
  v
get_current_profile()
  |
  +--> profiles table
  |
  v
require_teacher() or require_student()
  |
  v
route function
```

### Logout

```text
POST /auth/logout
  |
  v
get_bearer_token()
  |
  v
get_current_user()
  |
  v
logout_user()
  |
  v
Supabase admin.sign_out(token, "global")
```

## Roles

- `teacher`: can create courses, manage their own courses, and manage lectures.
- `student`: can browse courses and enroll.

## Important

- Supabase Auth checks the password. This backend never stores passwords.
- The user's token is passed to a separate Supabase client so database RLS sees the correct user.
- Never log tokens or passwords.
