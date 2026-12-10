# Configuration Feature

This folder holds shared Supabase configuration.

## Files

| File | Purpose |
|---|---|
| `read_supabase_settings.py` | Reads `SUPABASE_URL` and `SUPABASE_KEY` from `.env`. |
| `get_supabase_client.py` | Creates and reuses one shared Supabase client. |
| `get_supabase_client_for_user.py` | Creates a client that sends the logged-in user's token. |
| `read_mistral_settings.py` | Reads `MISTRAL_API_KEY` and `MISTRAL_MODEL` from `.env`. |
| `check_supabase_connection.py` | Sends a real request to Supabase for the health check. |
| `read_connection_result.py` | Converts the HTTP response into a simple status dictionary. |

## Execution order

### Health check

```text
GET /health
  |
  v
health_check()
  |
  v
check_supabase_connection()
  |
  +--> read_supabase_settings()
  |
  +--> httpx.get(...)
  |
  v
read_connection_result()
  |
  v
returns {"connected": true/false, "reason": "..."}
```

### Shared client

```text
First request
  |
  v
get_supabase_client()
  |
  v
read_supabase_settings()
  |
  v
create_client(...)
  |
  v
client is saved for later requests
```

### User client

```text
Protected request with a Bearer token
  |
  v
get_supabase_client_for_user(access_token)
  |
  v
read_supabase_settings()
  |
  v
create_client(...)
  |
  v
postgrest.auth(access_token)
  |
  v
Storage Authorization header is set
```

## Important

- `load_dotenv()` runs when `read_supabase_settings.py` is imported.
- The shared client cache lives only in `get_supabase_client.py`.
- Never log the API key or the user's access token.
