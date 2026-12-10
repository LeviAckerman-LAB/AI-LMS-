-- ============================================
-- FILE: 003_add_question_explanation.sql
-- FOLDER: migrations
--
-- PURPOSE:
-- Adds a short explanation column for generated questions.
--
-- INPUT:
-- Existing public.questions table.
--
-- PROCESS:
-- Step 1: Add the explanation column when it does not exist.
--
-- OUTPUT:
-- Questions can store the AI-generated explanation.
--
-- NOTE:
-- Run this in the Supabase SQL Editor after approval.
-- This file does not change any RLS policy.
-- ============================================

alter table public.questions
add column if not exists explanation text not null default '';
