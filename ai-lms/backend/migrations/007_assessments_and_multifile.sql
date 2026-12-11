-- ============================================================
-- MIGRATION 007: Multi-file lectures, unified assessments,
-- timed attempts, and assessment/submission storage buckets.
--
-- This migration is idempotent: it only adds missing columns,
-- constraints, buckets, and policies, so it is safe to re-run.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Lectures: remember the uploaded file type and MIME type.
-- ------------------------------------------------------------
alter table public.lectures
    add column if not exists file_type text not null default 'pdf',
    add column if not exists mime_type text;

comment on column public.lectures.file_type is
    'Lowercase file extension without the dot: pdf, docx, pptx, xlsx, txt, csv, zip, png, jpg, jpeg.';
comment on column public.lectures.mime_type is
    'Browser-provided MIME type captured at upload time.';

-- ------------------------------------------------------------
-- 2. Exams become the unified "Assessments" table.
--    The existing status column stays the publish toggle so the
--    current app keeps working: draft == unpublished.
-- ------------------------------------------------------------
alter table public.exams
    add column if not exists assessment_type text not null default 'exam',
    add column if not exists creation_mode text not null default 'ai',
    add column if not exists attachment_url text,
    add column if not exists attachment_name text,
    add column if not exists attachment_type text,
    add column if not exists time_limit_minutes integer not null default 30,
    add column if not exists available_from timestamptz,
    add column if not exists due_at timestamptz,
    add column if not exists instructions text;

comment on column public.exams.assessment_type is
    'Assessment category: exam, quiz, or activity.';
comment on column public.exams.creation_mode is
    'How the assessment was created: ai or manual_upload.';
comment on column public.exams.attachment_url is
    'Private storage path for manually uploaded assessment files.';
comment on column public.exams.time_limit_minutes is
    'Server-enforced countdown in minutes. Zero means no timer.';

do $$
begin
    if not exists (
        select 1 from pg_constraint
        where conname = 'exams_assessment_type_check'
    ) then
        alter table public.exams
            add constraint exams_assessment_type_check
            check (assessment_type in ('exam', 'quiz', 'activity'));
    end if;

    if not exists (
        select 1 from pg_constraint
        where conname = 'exams_creation_mode_check'
    ) then
        alter table public.exams
            add constraint exams_creation_mode_check
            check (creation_mode in ('ai', 'manual_upload'));
    end if;

    if not exists (
        select 1 from pg_constraint
        where conname = 'exams_time_limit_minutes_check'
    ) then
        alter table public.exams
            add constraint exams_time_limit_minutes_check
            check (time_limit_minutes >= 0);
    end if;
end
$$;

-- Backfill sensible values for rows created before this migration.
update public.exams
set assessment_type = 'exam'
where assessment_type is null;

update public.exams
set creation_mode = 'ai'
where creation_mode is null;

-- ------------------------------------------------------------
-- 3. Attempts: expiry and uploaded response files.
-- ------------------------------------------------------------
alter table public.exam_attempts
    add column if not exists expires_at timestamptz,
    add column if not exists submission_file_url text,
    add column if not exists submission_file_name text;

alter table public.exam_attempts
    alter column started_at set default now();

comment on column public.exam_attempts.expires_at is
    'Server-side countdown deadline computed from started_at and the assessment limit.';
comment on column public.exam_attempts.submission_file_url is
    'Private storage path for a student-uploaded response file.';

create index if not exists exam_attempts_expires_at_index
    on public.exam_attempts (expires_at)
    where expires_at is not null;

-- Students only have column-level UPDATE access to submitted_at and
-- status, so attempt metadata is written through SECURITY DEFINER
-- helpers that still verify ownership.
create or replace function public.set_attempt_expiry(
    p_attempt_id uuid,
    p_expires_at timestamptz
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
    if auth.uid() is null then
        raise exception 'not_authenticated';
    end if;

    update public.exam_attempts
    set expires_at = p_expires_at
    where id = p_attempt_id
      and student_id = auth.uid()
      and status = 'in_progress';
end;
$$;

revoke all on function public.set_attempt_expiry(uuid, timestamptz) from public;
grant execute on function public.set_attempt_expiry(uuid, timestamptz) to authenticated;

create or replace function public.set_attempt_submission_file(
    p_attempt_id uuid,
    p_file_url text,
    p_file_name text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
    if auth.uid() is null then
        raise exception 'not_authenticated';
    end if;

    update public.exam_attempts
    set submission_file_url = p_file_url,
        submission_file_name = p_file_name
    where id = p_attempt_id
      and student_id = auth.uid()
      and status = 'in_progress';
end;
$$;

revoke all on function public.set_attempt_submission_file(uuid, text, text) from public;
grant execute on function public.set_attempt_submission_file(uuid, text, text) to authenticated;

-- ------------------------------------------------------------
-- 4. Storage buckets: widen the lecture bucket and add the
--    assessment and submission buckets.
-- ------------------------------------------------------------
update storage.buckets
set
    public = false,
    file_size_limit = 10485760,
    allowed_mime_types = array[
        'application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-powerpoint',
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'text/plain',
        'text/csv',
        'application/zip',
        'application/x-zip-compressed',
        'image/png',
        'image/jpeg'
    ]
where id = 'lectures';

insert into storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
values (
    'assessments',
    'assessments',
    false,
    10485760,
    array[
        'application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-powerpoint',
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'text/plain',
        'text/csv',
        'application/zip',
        'application/x-zip-compressed',
        'image/png',
        'image/jpeg'
    ]
)
on conflict (id) do update
set
    public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

insert into storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
values (
    'submissions',
    'submissions',
    false,
    10485760,
    array[
        'application/pdf',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-powerpoint',
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'text/plain',
        'text/csv',
        'application/zip',
        'application/x-zip-compressed',
        'image/png',
        'image/jpeg'
    ]
)
on conflict (id) do update
set
    public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- ------------------------------------------------------------
-- 4b. Attempt status: allow hard-closed attempts and add the
--     ownership-checked auto-close helper.
-- ------------------------------------------------------------
alter table public.exam_attempts
    drop constraint if exists exam_attempts_status_check;

alter table public.exam_attempts
    add constraint exam_attempts_status_check
    check (status in ('in_progress', 'submitted', 'graded', 'auto_closed'));

create or replace function public.auto_close_attempt(p_attempt_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
    if auth.uid() is null then
        raise exception 'not_authenticated';
    end if;

    update public.exam_attempts
    set status = 'auto_closed',
        submitted_at = coalesce(submitted_at, now())
    where id = p_attempt_id
      and student_id = auth.uid()
      and status = 'in_progress';
end;
$$;

revoke all on function public.auto_close_attempt(uuid) from public;
grant execute on function public.auto_close_attempt(uuid) to authenticated;

-- ------------------------------------------------------------
-- 5. Storage policies for assessment attachments.
--    Path shape: <course_id>/<uuid>_<safe_name>
-- ------------------------------------------------------------
drop policy if exists "assessment files read by course members"
    on storage.objects;
create policy "assessment files read by course members"
    on storage.objects
    for select
    to authenticated
    using (
        bucket_id = 'assessments'
        and (
            public.teaches_course(((storage.foldername(name))[1])::uuid)
            or public.is_enrolled(((storage.foldername(name))[1])::uuid)
        )
    );

drop policy if exists "assessment files inserted by owner"
    on storage.objects;
create policy "assessment files inserted by owner"
    on storage.objects
    for insert
    to authenticated
    with check (
        bucket_id = 'assessments'
        and public.teaches_course(((storage.foldername(name))[1])::uuid)
    );

drop policy if exists "assessment files updated by owner"
    on storage.objects;
create policy "assessment files updated by owner"
    on storage.objects
    for update
    to authenticated
    using (
        bucket_id = 'assessments'
        and public.teaches_course(((storage.foldername(name))[1])::uuid)
    )
    with check (
        bucket_id = 'assessments'
        and public.teaches_course(((storage.foldername(name))[1])::uuid)
    );

drop policy if exists "assessment files deleted by owner"
    on storage.objects;
create policy "assessment files deleted by owner"
    on storage.objects
    for delete
    to authenticated
    using (
        bucket_id = 'assessments'
        and public.teaches_course(((storage.foldername(name))[1])::uuid)
    );

-- ------------------------------------------------------------
-- 6. Storage policies for student submission files.
--    Path shape: <attempt_id>/<uuid>_<safe_name>
-- ------------------------------------------------------------
create or replace function public.can_submit_attempt(p_attempt_id uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
    select exists (
        select 1
        from public.exam_attempts
        where id = p_attempt_id
          and student_id = auth.uid()
          and status = 'in_progress'
    );
$$;

drop policy if exists "submission files read by attempt members"
    on storage.objects;
create policy "submission files read by attempt members"
    on storage.objects
    for select
    to authenticated
    using (
        bucket_id = 'submissions'
        and public.can_access_attempt(((storage.foldername(name))[1])::uuid)
    );

drop policy if exists "submission files inserted by attempt owner"
    on storage.objects;
create policy "submission files inserted by attempt owner"
    on storage.objects
    for insert
    to authenticated
    with check (
        bucket_id = 'submissions'
        and public.can_submit_attempt(((storage.foldername(name))[1])::uuid)
    );

drop policy if exists "submission files updated by attempt owner"
    on storage.objects;
create policy "submission files updated by attempt owner"
    on storage.objects
    for update
    to authenticated
    using (
        bucket_id = 'submissions'
        and public.can_submit_attempt(((storage.foldername(name))[1])::uuid)
    )
    with check (
        bucket_id = 'submissions'
        and public.can_submit_attempt(((storage.foldername(name))[1])::uuid)
    );

drop policy if exists "submission files deleted by attempt owner"
    on storage.objects;
create policy "submission files deleted by attempt owner"
    on storage.objects
    for delete
    to authenticated
    using (
        bucket_id = 'submissions'
        and public.can_submit_attempt(((storage.foldername(name))[1])::uuid)
    );

-- ------------------------------------------------------------
-- 7. Allow every extension the API validates. The application
--    enforces the extension allow-list, so the buckets keep no
--    MIME list of their own.
-- ------------------------------------------------------------
update storage.buckets
set allowed_mime_types = null
where id in ('lectures', 'assessments', 'submissions');

commit;
