-- ============================================================
-- FILE: 004_course_enrollment_codes.sql
-- FOLDER: migrations
--
-- PURPOSE:
-- Adds hashed enrollment codes and join-by-code behavior.
--
-- INPUT:
-- Existing courses, enrollments, and helper RLS functions.
--
-- PROCESS:
-- Step 1: Create the course_enrollment_codes table.
-- Step 2: Enable RLS so only the course teacher manages codes.
-- Step 3: Create a SECURITY DEFINER function that validates a
--         code and enrolls the current student.
--
-- OUTPUT:
-- Teachers can share one code instead of a course UUID.
--
-- NOTE:
-- Run this in the Supabase SQL Editor after approval.
-- The plaintext code is never stored; only its SHA-256 hash.
-- ============================================================

begin;

create table if not exists public.course_enrollment_codes (
    id uuid primary key default gen_random_uuid(),
    course_id uuid not null unique references public.courses (id) on delete cascade,
    code_hash text not null unique,
    code_hint text not null default '',
    is_open boolean not null default true,
    expires_at timestamptz,
    max_students integer check (max_students is null or max_students > 0),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

drop trigger if exists course_enrollment_codes_set_updated_at
on public.course_enrollment_codes;
create trigger course_enrollment_codes_set_updated_at
before update on public.course_enrollment_codes
for each row execute function public.set_updated_at();

create index if not exists course_enrollment_codes_course_id_idx
    on public.course_enrollment_codes (course_id);

alter table public.course_enrollment_codes enable row level security;

drop policy if exists enrollment_codes_select_owner
on public.course_enrollment_codes;
create policy enrollment_codes_select_owner
on public.course_enrollment_codes for select
to authenticated
using (public.teaches_course(course_id));

drop policy if exists enrollment_codes_insert_owner
on public.course_enrollment_codes;
create policy enrollment_codes_insert_owner
on public.course_enrollment_codes for insert
to authenticated
with check (public.teaches_course(course_id));

drop policy if exists enrollment_codes_update_owner
on public.course_enrollment_codes;
create policy enrollment_codes_update_owner
on public.course_enrollment_codes for update
to authenticated
using (public.teaches_course(course_id))
with check (public.teaches_course(course_id));

drop policy if exists enrollment_codes_delete_owner
on public.course_enrollment_codes;
create policy enrollment_codes_delete_owner
on public.course_enrollment_codes for delete
to authenticated
using (public.teaches_course(course_id));

create or replace function public.join_course_with_code(p_code_hash text)
returns table (enrollment_id uuid, course_id uuid)
language plpgsql
security definer
set search_path = public
as $$
declare
    selected_code public.course_enrollment_codes%rowtype;
    current_student_id uuid;
    new_enrollment_id uuid;
    current_student_count integer;
begin
    current_student_id := auth.uid();

    if current_student_id is null then
        raise exception 'not_authenticated';
    end if;

    if not public.is_student() then
        raise exception 'student_access_required';
    end if;

    select *
    into selected_code
    from public.course_enrollment_codes
    where code_hash = p_code_hash;

    if selected_code.id is null then
        raise exception 'invalid_enrollment_code';
    end if;

    if not selected_code.is_open then
        raise exception 'enrollment_closed';
    end if;

    if selected_code.expires_at is not null
       and selected_code.expires_at < now() then
        raise exception 'enrollment_expired';
    end if;

    select count(*)
    into current_student_count
    from public.enrollments
    where enrollments.course_id = selected_code.course_id;

    if selected_code.max_students is not null
       and current_student_count >= selected_code.max_students then
        raise exception 'course_full';
    end if;

    if exists (
        select 1
        from public.enrollments
        where enrollments.course_id = selected_code.course_id
          and enrollments.student_id = current_student_id
    ) then
        raise exception 'already_enrolled';
    end if;

    insert into public.enrollments (course_id, student_id)
    values (selected_code.course_id, current_student_id)
    returning id into new_enrollment_id;

    return query
    select new_enrollment_id, selected_code.course_id;
end;
$$;

revoke all on function public.join_course_with_code(text) from public;
grant execute on function public.join_course_with_code(text) to authenticated;

commit;
