-- ============================================================
-- AI-LMS - Phase 2 Database Schema
-- Target: Supabase PostgreSQL
--
-- HOW TO RUN:
--   Supabase Dashboard -> SQL Editor -> New query -> paste this
--   whole file -> Run.
--
-- This file is safe to run once. It contains NO destructive
-- statements (no DROP TABLE, DELETE, or TRUNCATE).
-- ============================================================

begin;

-- ============================================================
-- 1. Small helper: keep updated_at accurate
-- ============================================================
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;


-- ============================================================
-- 2. profiles
--    One row per Supabase Auth user.
--    role is ALWAYS 'student' at signup. Teachers are promoted
--    manually in the SQL Editor (see notes at the bottom).
-- ============================================================
create table if not exists public.profiles (
    id uuid primary key references auth.users (id) on delete cascade,
    full_name text not null default '',
    email text not null default '',
    role text not null default 'student'
        check (role in ('student', 'teacher')),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

-- Create the profile row automatically when Supabase Auth creates a user.
-- The role is hard-coded to 'student' so a registration request can
-- never make itself a teacher.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
    insert into public.profiles (id, full_name, email, role)
    values (
        new.id,
        coalesce(new.raw_user_meta_data ->> 'full_name', ''),
        coalesce(new.email, ''),
        'student'
    )
    on conflict (id) do nothing;
    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();


-- ============================================================
-- 3. courses
-- ============================================================
create table if not exists public.courses (
    id uuid primary key default gen_random_uuid(),
    teacher_id uuid not null references public.profiles (id) on delete cascade,
    title text not null,
    description text not null default '',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

drop trigger if exists courses_set_updated_at on public.courses;
create trigger courses_set_updated_at
before update on public.courses
for each row execute function public.set_updated_at();


-- ============================================================
-- 4. enrollments
-- ============================================================
create table if not exists public.enrollments (
    id uuid primary key default gen_random_uuid(),
    course_id uuid not null references public.courses (id) on delete cascade,
    student_id uuid not null references public.profiles (id) on delete cascade,
    enrolled_at timestamptz not null default now(),
    constraint enrollments_unique_student unique (course_id, student_id)
);


-- ============================================================
-- 5. lectures
--    file_path points to a PRIVATE Supabase Storage object
--    (bucket setup happens in Phase 5).
-- ============================================================
create table if not exists public.lectures (
    id uuid primary key default gen_random_uuid(),
    course_id uuid not null references public.courses (id) on delete cascade,
    title text not null,
    description text not null default '',
    file_path text not null default '',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

drop trigger if exists lectures_set_updated_at on public.lectures;
create trigger lectures_set_updated_at
before update on public.lectures
for each row execute function public.set_updated_at();


-- ============================================================
-- 6. exams
--    status: draft -> published -> closed
--    Students can see an exam only after it is published.
-- ============================================================
create table if not exists public.exams (
    id uuid primary key default gen_random_uuid(),
    course_id uuid not null references public.courses (id) on delete cascade,
    title text not null,
    description text not null default '',
    status text not null default 'draft'
        check (status in ('draft', 'published', 'closed')),
    duration_minutes integer not null default 60
        check (duration_minutes > 0),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

drop trigger if exists exams_set_updated_at on public.exams;
create trigger exams_set_updated_at
before update on public.exams
for each row execute function public.set_updated_at();


-- ============================================================
-- 7. questions
--    correct_option lives here, but students NEVER get direct
--    SELECT access to this table. They read the safe view
--    public.student_exam_questions instead (created below).
-- ============================================================
create table if not exists public.questions (
    id uuid primary key default gen_random_uuid(),
    exam_id uuid not null references public.exams (id) on delete cascade,
    question_text text not null,
    option_a text not null,
    option_b text not null,
    option_c text not null,
    option_d text not null,
    correct_option text not null
        check (correct_option in ('A', 'B', 'C', 'D')),
    points integer not null default 1
        check (points > 0),
    order_number integer not null default 0,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

drop trigger if exists questions_set_updated_at on public.questions;
create trigger questions_set_updated_at
before update on public.questions
for each row execute function public.set_updated_at();


-- ============================================================
-- 8. exam_attempts
--    One attempt per student per exam (unique constraint).
-- ============================================================
create table if not exists public.exam_attempts (
    id uuid primary key default gen_random_uuid(),
    exam_id uuid not null references public.exams (id) on delete cascade,
    student_id uuid not null references public.profiles (id) on delete cascade,
    status text not null default 'in_progress'
        check (status in ('in_progress', 'submitted', 'graded')),
    score integer
        check (score is null or score >= 0),
    total_points integer
        check (total_points is null or total_points >= 0),
    started_at timestamptz not null default now(),
    submitted_at timestamptz,
    constraint exam_attempts_unique_student unique (exam_id, student_id)
);


-- ============================================================
-- 9. student_answers
--    is_correct is calculated on the server during scoring.
--    Students may only insert/update selected_option.
-- ============================================================
create table if not exists public.student_answers (
    id uuid primary key default gen_random_uuid(),
    attempt_id uuid not null references public.exam_attempts (id) on delete cascade,
    question_id uuid not null references public.questions (id) on delete cascade,
    selected_option text
        check (selected_option is null or selected_option in ('A', 'B', 'C', 'D')),
    is_correct boolean,
    answered_at timestamptz not null default now(),
    constraint student_answers_unique_question unique (attempt_id, question_id)
);


-- ============================================================
-- 10. Indexes for common lookups
-- ============================================================
create index if not exists courses_teacher_id_idx
    on public.courses (teacher_id);

create index if not exists enrollments_course_id_idx
    on public.enrollments (course_id);
create index if not exists enrollments_student_id_idx
    on public.enrollments (student_id);

create index if not exists lectures_course_id_idx
    on public.lectures (course_id);

create index if not exists exams_course_id_idx
    on public.exams (course_id);

create index if not exists questions_exam_id_idx
    on public.questions (exam_id);

create index if not exists exam_attempts_exam_id_idx
    on public.exam_attempts (exam_id);
create index if not exists exam_attempts_student_id_idx
    on public.exam_attempts (student_id);

create index if not exists student_answers_attempt_id_idx
    on public.student_answers (attempt_id);
create index if not exists student_answers_question_id_idx
    on public.student_answers (question_id);


-- ============================================================
-- 11. Helper functions used inside RLS policies
--     SECURITY DEFINER lets these read tables without causing
--     infinite recursion between policies.
--     search_path is pinned for safety.
-- ============================================================
create or replace function public.is_teacher()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.profiles
        where id = auth.uid() and role = 'teacher'
    );
$$;

create or replace function public.is_student()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.profiles
        where id = auth.uid() and role = 'student'
    );
$$;

create or replace function public.teaches_course(p_course_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.courses
        where id = p_course_id and teacher_id = auth.uid()
    );
$$;

create or replace function public.is_enrolled(p_course_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.enrollments
        where course_id = p_course_id and student_id = auth.uid()
    );
$$;

create or replace function public.teaches_exam(p_exam_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.exams e
        join public.courses c on c.id = e.course_id
        where e.id = p_exam_id and c.teacher_id = auth.uid()
    );
$$;

create or replace function public.student_is_in_my_course(p_student_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.enrollments e
        join public.courses c on c.id = e.course_id
        where e.student_id = p_student_id and c.teacher_id = auth.uid()
    );
$$;

create or replace function public.is_my_teacher(p_teacher_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.courses c
        join public.enrollments e on e.course_id = c.id
        where c.teacher_id = p_teacher_id and e.student_id = auth.uid()
    );
$$;

create or replace function public.can_take_exam(p_exam_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.exams e
        join public.enrollments en on en.course_id = e.course_id
        where e.id = p_exam_id
          and e.status = 'published'
          and en.student_id = auth.uid()
    );
$$;

create or replace function public.can_access_attempt(p_attempt_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.exam_attempts a
        where a.id = p_attempt_id
          and (a.student_id = auth.uid() or public.teaches_exam(a.exam_id))
    );
$$;

create or replace function public.can_answer_attempt(p_attempt_id uuid, p_question_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select exists (
        select 1
        from public.exam_attempts a
        join public.questions q on q.exam_id = a.exam_id
        join public.exams e on e.id = a.exam_id
        where a.id = p_attempt_id
          and a.student_id = auth.uid()
          and a.status = 'in_progress'
          and e.status = 'published'
          and q.id = p_question_id
    );
$$;


-- ============================================================
-- 12. Enable Row Level Security on every table
-- ============================================================
alter table public.profiles enable row level security;
alter table public.courses enable row level security;
alter table public.enrollments enable row level security;
alter table public.lectures enable row level security;
alter table public.exams enable row level security;
alter table public.questions enable row level security;
alter table public.exam_attempts enable row level security;
alter table public.student_answers enable row level security;


-- ============================================================
-- 13. profiles policies
-- ============================================================
drop policy if exists profiles_select_own on public.profiles;
create policy profiles_select_own
on public.profiles for select
to authenticated
using (id = auth.uid());

drop policy if exists profiles_select_teacher_students on public.profiles;
create policy profiles_select_teacher_students
on public.profiles for select
to authenticated
using (public.student_is_in_my_course(id));

drop policy if exists profiles_select_enrolled_teacher on public.profiles;
create policy profiles_select_enrolled_teacher
on public.profiles for select
to authenticated
using (public.is_my_teacher(id));

drop policy if exists profiles_insert_own_student on public.profiles;
create policy profiles_insert_own_student
on public.profiles for insert
to authenticated
with check (id = auth.uid() and role = 'student');

drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own
on public.profiles for update
to authenticated
using (id = auth.uid())
with check (id = auth.uid());

-- Column-level protection: users may edit only their name.
-- They cannot change their own role (role promotion happens in
-- the SQL Editor / with the service role).
revoke update on public.profiles from anon, authenticated;
grant update (full_name) on public.profiles to authenticated;


-- ============================================================
-- 14. courses policies
--     Any logged-in user may browse the course catalog.
--     Only the owning teacher may create/update/delete.
-- ============================================================
drop policy if exists courses_select_authenticated on public.courses;
create policy courses_select_authenticated
on public.courses for select
to authenticated
using (true);

drop policy if exists courses_insert_teacher on public.courses;
create policy courses_insert_teacher
on public.courses for insert
to authenticated
with check (public.is_teacher() and teacher_id = auth.uid());

drop policy if exists courses_update_owner on public.courses;
create policy courses_update_owner
on public.courses for update
to authenticated
using (teacher_id = auth.uid())
with check (teacher_id = auth.uid());

drop policy if exists courses_delete_owner on public.courses;
create policy courses_delete_owner
on public.courses for delete
to authenticated
using (teacher_id = auth.uid());


-- ============================================================
-- 15. enrollments policies
-- ============================================================
drop policy if exists enrollments_select_own_or_teacher on public.enrollments;
create policy enrollments_select_own_or_teacher
on public.enrollments for select
to authenticated
using (student_id = auth.uid() or public.teaches_course(course_id));

drop policy if exists enrollments_insert_self on public.enrollments;
create policy enrollments_insert_self
on public.enrollments for insert
to authenticated
with check (student_id = auth.uid() and public.is_student());

drop policy if exists enrollments_delete_own_or_teacher on public.enrollments;
create policy enrollments_delete_own_or_teacher
on public.enrollments for delete
to authenticated
using (student_id = auth.uid() or public.teaches_course(course_id));


-- ============================================================
-- 16. lectures policies
-- ============================================================
drop policy if exists lectures_select_course_members on public.lectures;
create policy lectures_select_course_members
on public.lectures for select
to authenticated
using (public.teaches_course(course_id) or public.is_enrolled(course_id));

drop policy if exists lectures_insert_teacher on public.lectures;
create policy lectures_insert_teacher
on public.lectures for insert
to authenticated
with check (public.teaches_course(course_id));

drop policy if exists lectures_update_teacher on public.lectures;
create policy lectures_update_teacher
on public.lectures for update
to authenticated
using (public.teaches_course(course_id))
with check (public.teaches_course(course_id));

drop policy if exists lectures_delete_teacher on public.lectures;
create policy lectures_delete_teacher
on public.lectures for delete
to authenticated
using (public.teaches_course(course_id));


-- ============================================================
-- 17. exams policies
--     Enrolled students see only published/closed exams.
-- ============================================================
drop policy if exists exams_select_members on public.exams;
create policy exams_select_members
on public.exams for select
to authenticated
using (
    public.teaches_course(course_id)
    or (public.is_enrolled(course_id) and status in ('published', 'closed'))
);

drop policy if exists exams_insert_teacher on public.exams;
create policy exams_insert_teacher
on public.exams for insert
to authenticated
with check (public.teaches_course(course_id));

drop policy if exists exams_update_teacher on public.exams;
create policy exams_update_teacher
on public.exams for update
to authenticated
using (public.teaches_course(course_id))
with check (public.teaches_course(course_id));

drop policy if exists exams_delete_teacher on public.exams;
create policy exams_delete_teacher
on public.exams for delete
to authenticated
using (public.teaches_course(course_id));


-- ============================================================
-- 18. questions policies
--     IMPORTANT: there is NO select policy for students here.
--     Students cannot read correct_option from this table.
--     They use public.student_exam_questions (below).
-- ============================================================
drop policy if exists questions_select_teacher on public.questions;
create policy questions_select_teacher
on public.questions for select
to authenticated
using (public.teaches_exam(exam_id));

drop policy if exists questions_insert_teacher on public.questions;
create policy questions_insert_teacher
on public.questions for insert
to authenticated
with check (public.teaches_exam(exam_id));

drop policy if exists questions_update_teacher on public.questions;
create policy questions_update_teacher
on public.questions for update
to authenticated
using (public.teaches_exam(exam_id))
with check (public.teaches_exam(exam_id));

drop policy if exists questions_delete_teacher on public.questions;
create policy questions_delete_teacher
on public.questions for delete
to authenticated
using (public.teaches_exam(exam_id));


-- ============================================================
-- 19. Student-safe view of questions (no correct_option)
--     The view runs with owner privileges so it can read the
--     questions table, but it only returns safe columns and
--     only for exams the student is enrolled in and that are
--     published/closed.
-- ============================================================
create or replace view public.student_exam_questions
with (security_invoker = false)
as
select
    q.id,
    q.exam_id,
    q.question_text,
    q.option_a,
    q.option_b,
    q.option_c,
    q.option_d,
    q.points,
    q.order_number
from public.questions q
join public.exams e on e.id = q.exam_id
where e.status in ('published', 'closed')
  and public.is_enrolled(e.course_id);

revoke all on public.student_exam_questions from anon, public;
grant select on public.student_exam_questions to authenticated;
grant select on public.student_exam_questions to service_role;


-- ============================================================
-- 20. exam_attempts policies
-- ============================================================
drop policy if exists exam_attempts_select_owner_or_teacher on public.exam_attempts;
create policy exam_attempts_select_owner_or_teacher
on public.exam_attempts for select
to authenticated
using (student_id = auth.uid() or public.teaches_exam(exam_id));

drop policy if exists exam_attempts_insert_student on public.exam_attempts;
create policy exam_attempts_insert_student
on public.exam_attempts for insert
to authenticated
with check (
    student_id = auth.uid()
    and public.is_student()
    and public.can_take_exam(exam_id)
);

drop policy if exists exam_attempts_update_own_open on public.exam_attempts;
create policy exam_attempts_update_own_open
on public.exam_attempts for update
to authenticated
using (student_id = auth.uid() and status = 'in_progress')
with check (student_id = auth.uid() and status in ('in_progress', 'submitted'));

-- Students may only mark an attempt submitted. Score fields and
-- is_correct are written later by the server-side scoring function.
revoke update on public.exam_attempts from anon, authenticated;
grant update (submitted_at, status) on public.exam_attempts to authenticated;


-- ============================================================
-- 21. student_answers policies
-- ============================================================
drop policy if exists student_answers_select_owner_or_teacher on public.student_answers;
create policy student_answers_select_owner_or_teacher
on public.student_answers for select
to authenticated
using (public.can_access_attempt(attempt_id));

drop policy if exists student_answers_insert_own_open on public.student_answers;
create policy student_answers_insert_own_open
on public.student_answers for insert
to authenticated
with check (public.can_answer_attempt(attempt_id, question_id));

drop policy if exists student_answers_update_own_open on public.student_answers;
create policy student_answers_update_own_open
on public.student_answers for update
to authenticated
using (public.can_answer_attempt(attempt_id, question_id))
with check (public.can_answer_attempt(attempt_id, question_id));

drop policy if exists student_answers_delete_own_open on public.student_answers;
create policy student_answers_delete_own_open
on public.student_answers for delete
to authenticated
using (public.can_answer_attempt(attempt_id, question_id));

-- Students may not set is_correct themselves.
revoke insert, update on public.student_answers from anon, authenticated;
grant insert (attempt_id, question_id, selected_option) on public.student_answers to authenticated;
grant update (selected_option) on public.student_answers to authenticated;


commit;

-- ============================================================
-- HOW TO CREATE A TEACHER (run manually in SQL Editor ONLY)
-- ============================================================
-- 1. The person registers normally through the app (role = student).
-- 2. Find their user id in Authentication -> Users.
-- 3. Run this in the SQL Editor (replace the UUID):
--
--    update public.profiles
--    set role = 'teacher'
--    where id = 'PASTE-USER-UUID-HERE';
--
-- The SQL Editor uses a privileged role, so it is allowed to
-- change "role". The normal API/authenticated role is not.
-- ============================================================
