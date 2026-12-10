-- ============================================================
-- Phase 5: private Storage bucket for lecture PDFs
-- Run this AFTER 001_initial_schema.sql in the Supabase SQL Editor.
--
-- Files are stored as: <course_id>/<random>_<filename>.pdf
-- The first folder (course_id) decides who may read or write the file.
-- ============================================================

insert into storage.buckets (
    id,
    name,
    public,
    file_size_limit,
    allowed_mime_types
)
values (
    'lectures',
    'lectures',
    false,
    10485760,
    array['application/pdf']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

-- Remove old copies so this script can be run again safely.
drop policy if exists "lectures_storage_select_course_members" on storage.objects;
drop policy if exists "lectures_storage_insert_teacher" on storage.objects;
drop policy if exists "lectures_storage_update_teacher" on storage.objects;
drop policy if exists "lectures_storage_delete_teacher" on storage.objects;

-- Teachers of the course and enrolled students may download files.
create policy "lectures_storage_select_course_members"
on storage.objects for select
to authenticated
using (
    bucket_id = 'lectures'
    and (
        public.teaches_course(((storage.foldername(name))[1])::uuid)
        or public.is_enrolled(((storage.foldername(name))[1])::uuid)
    )
);

-- Only the teacher who owns the course may upload files.
create policy "lectures_storage_insert_teacher"
on storage.objects for insert
to authenticated
with check (
    bucket_id = 'lectures'
    and public.teaches_course(((storage.foldername(name))[1])::uuid)
);

-- Only the teacher who owns the course may replace files.
create policy "lectures_storage_update_teacher"
on storage.objects for update
to authenticated
using (
    bucket_id = 'lectures'
    and public.teaches_course(((storage.foldername(name))[1])::uuid)
)
with check (
    bucket_id = 'lectures'
    and public.teaches_course(((storage.foldername(name))[1])::uuid)
);

-- Only the teacher who owns the course may delete files.
create policy "lectures_storage_delete_teacher"
on storage.objects for delete
to authenticated
using (
    bucket_id = 'lectures'
    and public.teaches_course(((storage.foldername(name))[1])::uuid)
);
