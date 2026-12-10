# Enrollment

`router.py` collects two endpoints. They retain the `Courses` API tag. `models.py` defines `EnrollmentResponse` and `EnrolledStudent`.

| File | Purpose |
| --- | --- |
| `enroll_student.py` | `POST /courses/{course_id}/enroll`: enroll the current student. |
| `list_enrolled_students.py` | `GET /courses/{course_id}/students`: list students for the course owner. |

## Execution order

```text
Student request -> authentication -> require_student
  -> enroll_student -> get_course_or_404 -> insert enrollment -> response

Teacher request -> authentication -> require_teacher
  -> list_enrolled_students -> get_course_or_404 -> check_course_owner
  -> fetch enrollments -> fetch matching profiles -> combine rows -> response
```

A duplicate enrollment returns HTTP 409. An empty enrollment list returns `[]`. Both operations use the user's client and the existing database policies.
