-- ============================================================
-- FILE: 006_allow_teacher_signup_role.sql
-- FOLDER: migrations
--
-- PURPOSE:
-- Allows a new user to register as either a student or a teacher
-- by reading the requested role from Supabase Auth user_metadata.
--
-- INPUT:
-- The raw_user_meta_data JSON stored on the new auth.users row,
-- for example {"full_name": "Alex Morgan", "role": "teacher"}.
--
-- PROCESS:
-- Step 1: Read the requested role from new.raw_user_meta_data.
-- Step 2: If it is exactly 'teacher', insert a teacher profile.
-- Step 3: Otherwise insert a student profile (safe default).
-- Step 4: Re-create the auth.users insert trigger safely.
--
-- OUTPUT:
-- A profiles row whose role is always 'student' or 'teacher',
-- so the existing check constraint can never be bypassed.
--
-- NOTE:
-- This migration is non-destructive. It does NOT drop tables,
-- delete rows, or change existing RLS policies.
-- Run it once in the Supabase SQL Editor.
-- ============================================================

begin;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
    requested_role text;
begin
    -- Step 1: Read the requested role from the Auth metadata.
    requested_role := new.raw_user_meta_data ->> 'role';

    -- Step 2: Only the exact value 'teacher' is allowed through.
    if requested_role = 'teacher' then
        insert into public.profiles (id, full_name, email, role)
        values (
            new.id,
            coalesce(new.raw_user_meta_data ->> 'full_name', ''),
            coalesce(new.email, ''),
            'teacher'
        )
        on conflict (id) do nothing;

    -- Step 3: Any other value safely becomes a student.
    else
        insert into public.profiles (id, full_name, email, role)
        values (
            new.id,
            coalesce(new.raw_user_meta_data ->> 'full_name', ''),
            coalesce(new.email, ''),
            'student'
        )
        on conflict (id) do nothing;
    end if;

    return new;
end;
$$;

-- Step 4: Re-create the trigger so it points at the new function.
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();


commit;
