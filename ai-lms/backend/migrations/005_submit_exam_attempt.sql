-- ============================================================
-- FILE: 005_submit_exam_attempt.sql
-- FOLDER: migrations
--
-- PURPOSE:
-- Scores exam attempts and returns a safe review.
--
-- INPUT:
-- Existing exam_attempts, student_answers, questions, and exams.
--
-- PROCESS:
-- Step 1: Verify the attempt belongs to the current student.
-- Step 2: Mark each saved answer correct or incorrect.
-- Step 3: Calculate the score from question points.
-- Step 4: Mark the attempt graded.
-- Step 5: Provide a review function for submitted attempts.
--
-- OUTPUT:
-- Server-side scoring that students cannot tamper with.
--
-- NOTE:
-- Run this in the Supabase SQL Editor after approval.
-- ============================================================

begin;

create or replace function public.submit_exam_attempt(p_attempt_id uuid)
returns table (
    attempt_id uuid,
    score integer,
    total_points integer,
    status text
)
language plpgsql
security definer
set search_path = public
as $$
declare
    selected_attempt public.exam_attempts%rowtype;
    calculated_score integer;
    calculated_total integer;
begin
    if auth.uid() is null then
        raise exception 'not_authenticated';
    end if;

    select *
    into selected_attempt
    from public.exam_attempts
    where id = p_attempt_id;

    if selected_attempt.id is null then
        raise exception 'attempt_not_found';
    end if;

    if selected_attempt.student_id <> auth.uid() then
        raise exception 'not_your_attempt';
    end if;

    if selected_attempt.status <> 'in_progress' then
        raise exception 'attempt_already_submitted';
    end if;

    update public.student_answers as answers
    set is_correct = (answers.selected_option = questions.correct_option)
    from public.questions as questions
    where answers.attempt_id = p_attempt_id
      and answers.question_id = questions.id;

    select
        coalesce(sum(
            case
                when answers.is_correct then questions.points
                else 0
            end
        ), 0),
        coalesce(sum(questions.points), 0)
    into calculated_score, calculated_total
    from public.questions as questions
    left join public.student_answers as answers
        on answers.question_id = questions.id
       and answers.attempt_id = p_attempt_id
    where questions.exam_id = selected_attempt.exam_id;

    update public.exam_attempts
    set status = 'graded',
        score = calculated_score,
        total_points = calculated_total,
        submitted_at = now()
    where id = p_attempt_id;

    return query
    select
        p_attempt_id,
        calculated_score,
        calculated_total,
        'graded'::text;
end;
$$;

revoke all on function public.submit_exam_attempt(uuid) from public;
grant execute on function public.submit_exam_attempt(uuid) to authenticated;

create or replace function public.get_attempt_review(p_attempt_id uuid)
returns table (
    question_id uuid,
    question_text text,
    option_a text,
    option_b text,
    option_c text,
    option_d text,
    selected_option text,
    correct_option text,
    is_correct boolean,
    explanation text,
    points integer,
    order_number integer
)
language sql
stable
security definer
set search_path = public
as $$
    select
        questions.id,
        questions.question_text,
        questions.option_a,
        questions.option_b,
        questions.option_c,
        questions.option_d,
        answers.selected_option,
        questions.correct_option,
        answers.is_correct,
        questions.explanation,
        questions.points,
        questions.order_number
    from public.exam_attempts as attempts
    join public.questions as questions
        on questions.exam_id = attempts.exam_id
    left join public.student_answers as answers
        on answers.attempt_id = attempts.id
       and answers.question_id = questions.id
    where attempts.id = p_attempt_id
      and attempts.status in ('submitted', 'graded')
      and (
          attempts.student_id = auth.uid()
          or public.teaches_exam(attempts.exam_id)
      )
    order by questions.order_number;
$$;

revoke all on function public.get_attempt_review(uuid) from public;
grant execute on function public.get_attempt_review(uuid) to authenticated;

commit;
