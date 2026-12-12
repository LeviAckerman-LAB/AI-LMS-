-- ============================================================
-- MIGRATION 008: Manual teacher grading for file submissions.
--
-- Adds numeric grade fields to attempts and a SECURITY DEFINER
-- helper so a course teacher can grade a submitted attempt
-- without broad table UPDATE access. This migration is
-- idempotent and safe to re-run.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Grade fields on attempts.
--    File submissions keep status = 'submitted' with a null
--    score until the teacher grades them.
-- ------------------------------------------------------------
alter table public.exam_attempts
    add column if not exists max_score double precision,
    add column if not exists teacher_feedback text,
    add column if not exists graded_at timestamptz;

-- Manual grades can be fractional, so widen the score column.
alter table public.exam_attempts
    alter column score type double precision using score::double precision;

do $$
begin
    if not exists (
        select 1 from pg_constraint
        where conname = 'exam_attempts_max_score_check'
    ) then
        alter table public.exam_attempts
            add constraint exam_attempts_max_score_check
            check (max_score is null or max_score > 0);
    end if;
end
$$;

comment on column public.exam_attempts.max_score is
    'Maximum possible points assigned by the teacher during manual grading.';
comment on column public.exam_attempts.teacher_feedback is
    'Optional feedback written by the teacher when grading a submission.';
comment on column public.exam_attempts.graded_at is
    'Timestamp when the teacher saved the manual grade.';

-- ------------------------------------------------------------
-- 2. Teacher-only grading helper.
--    The function verifies the caller teaches the attempt's exam,
--    validates the score bounds, and writes the grade.
-- ------------------------------------------------------------
create or replace function public.grade_attempt(
    p_attempt_id uuid,
    p_score double precision,
    p_max_score double precision,
    p_feedback text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
    selected_exam_id uuid;
begin
    if auth.uid() is null then
        raise exception 'not_authenticated';
    end if;

    if p_max_score is null or p_max_score <= 0 then
        raise exception 'invalid_max_score';
    end if;

    if p_score is null or p_score < 0 or p_score > p_max_score then
        raise exception 'invalid_score';
    end if;

    select exam_id
    into selected_exam_id
    from public.exam_attempts
    where id = p_attempt_id;

    if selected_exam_id is null then
        raise exception 'attempt_not_found';
    end if;

    if not public.teaches_exam(selected_exam_id) then
        raise exception 'not_course_teacher';
    end if;

    update public.exam_attempts
    set score = p_score,
        max_score = p_max_score,
        teacher_feedback = p_feedback,
        status = 'graded',
        graded_at = now()
    where id = p_attempt_id;
end;
$$;

revoke all on function public.grade_attempt(uuid, double precision, double precision, text)
    from public;
grant execute on function public.grade_attempt(uuid, double precision, double precision, text)
    to authenticated;

commit;
