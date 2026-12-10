# Lectures and PDFs

`router.py` collects lecture endpoints. `models.py` defines response and update fields. `constants.py` defines the `lectures` bucket, 10 MB upload limit, and 3,600-second signed URL lifetime.

## Upload flow

| File | Purpose |
| --- | --- |
| `create_lecture.py` | Coordinates `POST /courses/{course_id}/lectures`. |
| `validate_pdf.py` | Checks content type, size, and `%PDF-` signature. |
| `build_storage_path.py` | Builds a unique path under the course ID. |
| `upload_pdf.py` | Uploads bytes to Supabase Storage. |

```text
Authentication -> require_teacher -> create_lecture
  -> get_course_or_404 -> check_course_owner
  -> validate_pdf -> build_storage_path -> upload_pdf
  -> insert lecture row -> response
```

`create_lecture.py` is the coordinator: it calls the helper functions and then
saves the database row. If saving fails, it calls `delete_pdf()` to attempt
cleanup. The helpers are not independent API requests.

## Other functions

| File | Purpose |
| --- | --- |
| `list_lectures.py` | `GET /courses/{course_id}/lectures`: verify course visibility, then list lectures. |
| `get_lecture.py` | `GET /lectures/{lecture_id}`: return a visible lecture. |
| `update_lecture.py` | `PUT /lectures/{lecture_id}`: check ownership, then update details. |
| `delete_lecture.py` | `DELETE /lectures/{lecture_id}`: check ownership, delete the row, then attempt PDF cleanup. |
| `download_lecture.py` | `GET /lectures/{lecture_id}/download`: return a signed PDF link. |
| `get_lecture_or_404.py` | Query one lecture using the user's client. |
| `delete_pdf.py` | Attempt storage removal; log storage failures. |
| `create_signed_url.py` | Request and validate a temporary download URL. |

## Download flow

```text
Authentication -> download_lecture -> get_lecture_or_404
  -> check file path -> create_signed_url -> URL and expiry response
```

Database and Storage requests carry the user's token. PDF validation checks the header signature; it does not parse the full PDF document.
