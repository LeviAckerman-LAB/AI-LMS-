# ============================================
# FILE: attempt_expiry.py
# FOLDER: app/exams
#
# PURPOSE:
# Shares timestamp parsing, availability windows, and hard-close checks.
#
# INPUT:
# Attempt rows, assessment rows, or timestamp values.
#
# PROCESS:
# Step 1: Parse and normalize ISO timestamps into UTC datetimes.
# Step 2: Compute the effective deadline from the timer and due date.
# Step 3: Compare the deadline with the current time using a small grace.
# Step 4: Compute the student-visible assessment window status.
#
# OUTPUT:
# Parsed datetimes, an expiry flag, and a computed status string.
# ============================================

from datetime import datetime, timedelta, timezone


def parse_timestamp(value) -> datetime | None:
    if value is None:
        return None

    if isinstance(value, datetime):
        timestamp = value

    else:
        timestamp_text = str(value).strip()
        if len(timestamp_text) == 0:
            return None

        normalized_text = timestamp_text.replace("Z", "+00:00")
        try:
            timestamp = datetime.fromisoformat(normalized_text)

        except ValueError:
            return None

    if timestamp.tzinfo is None:
        timestamp = timestamp.replace(tzinfo=timezone.utc)

    return timestamp


def normalize_iso_timestamp(value: str | None) -> str | None:
    if value is None:
        return None

    trimmed_value = value.strip()
    if len(trimmed_value) == 0:
        return None

    parsed_value = parse_timestamp(trimmed_value)
    if parsed_value is None:
        raise ValueError("timestamp must be an ISO date-time value")

    return parsed_value.isoformat()


def compute_effective_expires_at(
    attempt: dict,
    exam: dict | None = None,
) -> datetime | None:
    attempt_expires_at = parse_timestamp(attempt.get("expires_at"))

    if attempt_expires_at is None and exam is not None:
        raw_limit = exam.get("time_limit_minutes")
        if raw_limit is None:
            raw_limit = exam.get("duration_minutes")

        try:
            limit_minutes = int(raw_limit)

        except (TypeError, ValueError):
            limit_minutes = 0

        if limit_minutes > 0:
            attempt_started_at = parse_timestamp(attempt.get("started_at"))
            if attempt_started_at is not None:
                attempt_expires_at = attempt_started_at + timedelta(
                    minutes=limit_minutes
                )

    exam_due_at = None
    if exam is not None:
        exam_due_at = parse_timestamp(exam.get("due_at"))

    if attempt_expires_at is None:
        return exam_due_at

    if exam_due_at is None:
        return attempt_expires_at

    if exam_due_at < attempt_expires_at:
        return exam_due_at

    return attempt_expires_at


def is_past_hard_close(
    attempt: dict,
    exam: dict | None = None,
    grace_seconds: int = 5,
) -> bool:
    effective_expires_at = compute_effective_expires_at(attempt, exam)
    if effective_expires_at is None:
        return False

    close_time = effective_expires_at + timedelta(seconds=grace_seconds)
    return datetime.now(timezone.utc) > close_time


def is_attempt_expired(attempt: dict, exam: dict | None = None) -> bool:
    effective_expires_at = compute_effective_expires_at(attempt, exam)
    if effective_expires_at is None:
        return False

    return datetime.now(timezone.utc) >= effective_expires_at


def assessment_computed_status(exam: dict) -> str:
    exam_status = str(exam.get("status") or "").strip().lower()
    if exam_status == "draft":
        return "draft"

    now = datetime.now(timezone.utc)

    available_from = parse_timestamp(exam.get("available_from"))
    if available_from is not None and now < available_from:
        return "scheduled"

    due_at = parse_timestamp(exam.get("due_at"))
    if exam_status == "closed":
        return "closed"

    if due_at is not None and now >= due_at:
        return "closed"

    return "open"
