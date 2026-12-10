# ============================================
# FILE: test_enrollment_codes.py
# FOLDER: tests
#
# PURPOSE:
# Verifies enrollment-code generation, hashing, and routing.
#
# INPUT:
# Code utility functions and the FastAPI app.
#
# PROCESS:
# Step 1: Check the readable code format.
# Step 2: Check that hashing ignores spaces, hyphens, and case.
# Step 3: Check that new endpoints are registered.
#
# OUTPUT:
# Passing pytest assertions.
# ============================================

from app.enrollment.generate_enrollment_code import generate_enrollment_code
from app.enrollment.hash_enrollment_code import hash_enrollment_code
from app.main import app


def test_generated_code_has_readable_format():
    code = generate_enrollment_code()
    assert len(code) == 9
    assert code[4] == "-"
    assert code.replace("-", "").isalnum()


def test_generated_codes_are_not_identical():
    codes = set()
    for _ in range(20):
        codes.add(generate_enrollment_code())
    assert len(codes) > 1


def test_hash_normalizes_case_spaces_and_hyphens():
    first_hash = hash_enrollment_code("ABCD-EFGH")
    second_hash = hash_enrollment_code(" abcd efgh ")
    assert first_hash == second_hash
    assert len(first_hash) == 64


def test_hash_changes_when_code_changes():
    first_hash = hash_enrollment_code("ABCD-EFGH")
    second_hash = hash_enrollment_code("ABCD-EFGJ")
    assert first_hash != second_hash


def test_new_routes_are_registered():
    paths = set(app.openapi()["paths"].keys())

    assert "/my-courses" in paths
    assert "/enrollments/join" in paths
    assert "/courses/{course_id}/enrollment-code" in paths
    assert "/courses/{course_id}/exams" in paths
    assert "/attempts/{attempt_id}/submit" in paths
    assert "/my-results" in paths
