# ============================================
# FILE: constants.py
# FOLDER: app/lectures
#
# PURPOSE:
# Defines shared PDF storage settings.
#
# INPUT:
# None.
#
# PROCESS:
# Step 1: Define values shared by PDF functions.
#
# OUTPUT:
# Bucket name, maximum PDF bytes, and signed URL lifetime.
# ============================================

lecture_bucket = "lectures"
maximum_pdf_bytes = 10 * 1024 * 1024
signed_url_seconds = 3600
