# AI-LMS Backend

Backend for the **AI-Powered Learning Management System** capstone project.

The backend includes Supabase connectivity, authentication, role checks,
courses, enrollment, lecture PDF uploads, and signed download links.

Application functions follow a one-function-per-file structure: each feature
folder contains `models.py`, `router.py`, and one module per operation (for
example `app/lectures/create_lecture.py`). Each feature's README describes its
execution flow.

## Project structure

```text
backend/
├── app/
│   ├── __init__.py
│   ├── main.py              # FastAPI app, CORS, feature routers
│   ├── configuration/       # Supabase/Mistral settings, clients, connection checks
│   ├── authentication/      # Accounts, tokens, profiles, roles
│   ├── courses/             # Course operations and ownership helpers
│   ├── enrollment/          # Enrollment and student listing
│   ├── lectures/            # Lecture CRUD, PDF storage, signed downloads
│   ├── exams/               # PDF text extraction and AI exam generation
│   └── health/              # Welcome and health endpoints
├── tests/                   # Authentication, courses, lectures, exams, PDF, health tests
├── migrations/              # Existing database schema and policies
├── .env                     # real secrets (never commit)
├── .gitignore
├── requirements.txt
└── README.md
```

## 1. Environment variables

Create `backend/.env` and fill in your Supabase project values:

```env
SUPABASE_URL=https://your-project-id.supabase.co
SUPABASE_KEY=your-supabase-publishable-or-anon-key
```

Notes:

- Use the **project URL** (the part before `/rest/v1`). If you copy the REST URL
  that ends in `/rest/v1/`,
  `app/configuration/read_supabase_settings.py` removes it automatically.
- Never put a `service_role` / secret key in this file while testing the public
  API, and never commit `.env`.
- `.env` is already listed in `.gitignore`.

## 2. Install dependencies

```powershell
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

## 3. Run the API

```powershell
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload
```

Open Swagger UI: <http://127.0.0.1:8000/docs>

## 4. Test the health endpoint

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
```

Example response when Supabase accepts the request but the schema is not yet created:

```json
{
  "status": "healthy",
  "service": "AI-LMS Backend",
  "database": "connected",
  "reason": "auth_ok_schema_not_created"
}
```

`auth_ok_schema_not_created` means the tables are not available yet. It proves
that Supabase accepted the key and answered the request. With the schema
installed, the reason reflects the successful database response.

If the key or project URL is wrong the endpoint returns HTTP `503` with
`"database": "disconnected"` and a short `reason` such as
`invalid_or_unauthorized_key` or `network_error`.

## 5. Run the automated tests

```powershell
.\.venv\Scripts\python.exe -m pytest -v
```

The tests mock the network call, so they do not need an internet connection.

## How the connection check works

`get_supabase_client()` only creates the SDK client; it does not prove the
database is reachable. `check_supabase_connection()` sends a real HTTP request
to the `profiles` table:

| Status from Supabase          | Meaning                                       |
| ----------------------------- | --------------------------------------------- |
| `200` / `206`                 | Connected, table exists                       |
| `404` + `PGRST205`            | Connected, table not created yet (Phase 1)    |
| `401` / `403`                 | Invalid or unauthorized key                   |
| Request error                 | Network / DNS / wrong project URL             |

The API key is never returned in a response or written to logs.

## Debugging guide

| File                        | Inspect when...                                      |
| --------------------------- | ---------------------------------------------------- |
| `app/health/health_check.py` | The health route returns the wrong status/JSON |
| `app/configuration/`        | `.env` values are not loading or the probe fails     |
| `tests/test_health.py`      | A test fails or you want to see expected behavior    |
| `backend/.env`              | Supabase URL/key are wrong (do not share this file)  |
