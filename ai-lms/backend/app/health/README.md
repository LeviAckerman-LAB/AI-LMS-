# Health

`router.py` collects the two public endpoints.

| File | Purpose |
| --- | --- |
| `home.py` | `GET /`: welcome message and running status. |
| `health_check.py` | `GET /health`: check Supabase connectivity. |

## Execution order

```text
GET / -> home -> welcome response

GET /health -> health_check -> check_supabase_connection
  -> read_supabase_settings -> HTTP request -> read_connection_result
  -> HTTP 200 when connected, HTTP 503 when disconnected
```

The configuration feature handles connection settings and the external request. The health endpoint formats the response and logs connection failures.
