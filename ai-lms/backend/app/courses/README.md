# Courses

Each function is its own Python file. `router.py` collects the four endpoint routers; `models.py` defines course request and response fields.

| File | Purpose |
| --- | --- |
| `list_courses.py` | `GET /courses`: list visible courses, newest first. |
| `create_course.py` | `POST /courses`: create a course as a teacher. |
| `get_course.py` | `GET /courses/{course_id}`: return one course. |
| `update_course.py` | `PUT /courses/{course_id}`: update an owned course. |
| `get_course_or_404.py` | Load a visible course or return an HTTP error. |
| `check_course_owner.py` | Check the teacher ID against the profile ID. |

## Execution order

All endpoints first use authentication dependencies. Teacher-only endpoints also run `require_teacher()`.

```text
list_courses -> courses query -> response rows
create_course -> build row with teacher ID -> insert -> created course
get_course -> get_course_or_404 -> course
update_course -> get_course_or_404 -> check_course_owner
              -> collect changes -> update -> course
```

These are separate operations, so they are not numbered. Queries use the current user's Supabase client so RLS applies. Enrollment endpoints live in `app/enrollment` and reuse the course lookup and ownership functions.
