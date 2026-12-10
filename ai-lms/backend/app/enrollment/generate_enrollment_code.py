# ============================================
# FILE: generate_enrollment_code.py
# FOLDER: app/enrollment
#
# PURPOSE:
# Creates a short, readable, high-entropy enrollment code.
#
# INPUT:
# No input.
#
# PROCESS:
# Step 1: Pick random characters from an unambiguous alphabet.
# Step 2: Group the characters as XXXX-XXXX for easy sharing.
#
# OUTPUT:
# A code string such as "K7MD-P4XQ".
# ============================================

import secrets

code_alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


def generate_enrollment_code() -> str:
    first_group = "".join(secrets.choice(code_alphabet) for _ in range(4))
    second_group = "".join(secrets.choice(code_alphabet) for _ in range(4))
    return f"{first_group}-{second_group}"
