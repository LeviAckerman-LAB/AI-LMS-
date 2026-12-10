# ============================================
# FILE: constants.py
# FOLDER: app/exams/generate_exam
#
# PURPOSE:
# Defines shared exam generation settings.
#
# INPUT:
# None.
#
# PROCESS:
# Step 1: Define supported question counts and difficulties.
# Step 2: Define the Mistral API address and timeout.
# Step 3: Define safe text length limits.
#
# OUTPUT:
# Values used by the exam generation functions.
# ============================================

allowed_question_counts = [5, 10, 20, 30]
allowed_difficulties = ["easy", "medium", "hard"]

mistral_api_url = "https://api.mistral.ai/v1/chat/completions"
mistral_timeout_seconds = 60.0

maximum_question_characters = 2000
maximum_option_characters = 1000
maximum_explanation_characters = 1000
minimum_source_quote_characters = 10
maximum_source_quote_characters = 500
