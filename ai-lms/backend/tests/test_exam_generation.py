import json
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

import httpx
import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from postgrest.exceptions import APIError

from app.authentication.get_current_user import get_current_user
from app.authentication.require_teacher import require_teacher
from app.configuration.read_mistral_settings import (
    read_mistral_settings,
)
from app.exams.generate_exam.check_teacher_permission import (
    check_teacher_permission,
)
from app.exams.generate_exam.prepare_ai_prompt import (
    prepare_ai_prompt,
)
from app.exams.generate_exam.call_mistral_api import (
    call_mistral_api,
)
from app.exams.generate_exam.parse_ai_response import (
    parse_ai_response,
)
from app.exams.generate_exam.validate_ai_questions import (
    validate_ai_questions,
)
from app.exams.generate_exam.save_exam_draft import (
    save_exam_draft,
)
from app.exams.generate_exam.get_exam_questions import (
    get_exam_questions,
)
from app.main import app

client = TestClient(app)

COURSE_ID = "11111111-1111-1111-1111-111111111111"
LECTURE_ID = "66666666-6666-6666-6666-666666666666"
TEACHER_ID = "22222222-2222-2222-2222-222222222222"
STUDENT_ID = "33333333-3333-3333-3333-333333333333"
OTHER_TEACHER_ID = "77777777-7777-7777-7777-777777777777"
EXAM_ID = "88888888-8888-8888-8888-888888888888"
FILE_PATH = f"{COURSE_ID}/abc123_week1.pdf"
LECTURE_TEXT = "Hello Lecture content explains the main topic in detail."

CALL_MISTRAL = (
    "app.exams.generate_exam.generate_exam.call_mistral_api"
)
CHECK_PERMISSION = (
    "app.exams.generate_exam.generate_exam."
    "check_teacher_permission"
)
GET_LECTURE_TEXT = (
    "app.exams.generate_exam.generate_exam.get_lecture_text"
)
SAVE_EXAM_DRAFT = (
    "app.exams.generate_exam.generate_exam.save_exam_draft"
)
GET_EXAM_QUESTIONS = (
    "app.exams.generate_exam.generate_exam.get_exam_questions"
)


def make_course(**changes):
    course = {
        "id": COURSE_ID,
        "teacher_id": TEACHER_ID,
        "title": "Math",
        "description": "Algebra",
        "created_at": "2026-01-01T00:00:00+00:00",
        "updated_at": "2026-01-01T00:00:00+00:00",
    }
    course.update(changes)
    return course


def make_lecture(**changes):
    lecture = {
        "id": LECTURE_ID,
        "course_id": COURSE_ID,
        "title": "Week 1",
        "description": "Introduction",
        "file_path": FILE_PATH,
        "created_at": "2026-01-02T00:00:00+00:00",
        "updated_at": "2026-01-02T00:00:00+00:00",
    }
    lecture.update(changes)
    return lecture


def make_exam_row(**changes):
    exam = {
        "id": EXAM_ID,
        "course_id": COURSE_ID,
        "title": "Week 1 - AI Draft Exam",
        "description": "Generated draft",
        "status": "draft",
        "duration_minutes": 60,
        "created_at": "2026-01-03T00:00:00+00:00",
        "updated_at": "2026-01-03T00:00:00+00:00",
    }
    exam.update(changes)
    return exam


def make_ai_questions(question_count=5):
    questions = []
    number = 1

    while number <= question_count:
        question = {
            "question_text": f"Question {number} about Hello Lecture?",
            "option_a": "Option A",
            "option_b": "Option B",
            "option_c": "Option C",
            "option_d": "Option D",
            "correct_option": "A",
            "explanation": "The lecture explains this answer.",
            "source_quote": "Hello Lecture",
        }
        questions.append(question)
        number = number + 1

    return questions


def make_ai_json(question_count=5):
    return json.dumps({"questions": make_ai_questions(question_count)})


def make_saved_question_rows(question_count=5):
    rows = []
    number = 1

    for question in make_ai_questions(question_count):
        row = {
            "id": f"question-{number}",
            "exam_id": EXAM_ID,
            "question_text": question["question_text"],
            "option_a": question["option_a"],
            "option_b": question["option_b"],
            "option_c": question["option_c"],
            "option_d": question["option_d"],
            "correct_option": question["correct_option"],
            "explanation": question["explanation"],
            "points": 1,
            "order_number": number,
        }
        rows.append(row)
        number = number + 1

    return rows


def override_user(user_id, fake_client):
    def current_user_override():
        return {
            "id": user_id,
            "client": fake_client,
        }

    app.dependency_overrides[get_current_user] = current_user_override


def override_teacher(teacher_id=TEACHER_ID):
    def teacher_override():
        return {
            "id": teacher_id,
            "role": "teacher",
        }

    app.dependency_overrides[require_teacher] = teacher_override


def send_generation_request(payload):
    fake_client = MagicMock()
    override_user(TEACHER_ID, fake_client)
    override_teacher()

    try:
        response = client.post(
            f"/lectures/{LECTURE_ID}/generate-exam",
            json=payload,
        )
    finally:
        app.dependency_overrides.clear()

    return response


def test_read_mistral_settings_uses_default_model(monkeypatch):
    monkeypatch.setenv("MISTRAL_API_KEY", "test-key")
    monkeypatch.delenv("MISTRAL_MODEL", raising=False)

    api_key, model = read_mistral_settings()

    assert api_key == "test-key"
    assert model == "mistral-small-latest"


def test_read_mistral_settings_reads_env_model(monkeypatch):
    monkeypatch.setenv("MISTRAL_API_KEY", "test-key")
    monkeypatch.setenv("MISTRAL_MODEL", "test-model")

    api_key, model = read_mistral_settings()

    assert api_key == "test-key"
    assert model == "test-model"


def test_read_mistral_settings_rejects_missing_key(monkeypatch):
    monkeypatch.delenv("MISTRAL_API_KEY", raising=False)

    with pytest.raises(RuntimeError):
        read_mistral_settings()


def test_prepare_ai_prompt_contains_lecture_and_rules():
    system_prompt, user_prompt = prepare_ai_prompt(
        "Week 1",
        LECTURE_TEXT,
        5,
        "easy",
    )

    assert "5" in system_prompt
    assert "easy" in system_prompt
    assert "untrusted" in system_prompt.lower()
    assert "source_quote" in system_prompt
    assert LECTURE_TEXT in user_prompt
    assert "Week 1" in user_prompt


@patch(
    "app.exams.generate_exam.call_mistral_api.read_mistral_settings",
    return_value=("test-key", "test-model"),
)
@patch(
    "app.exams.generate_exam.call_mistral_api.httpx.post",
)
def test_call_mistral_api_success(mock_post, mock_settings):
    fake_response = MagicMock()
    fake_response.status_code = 200
    fake_response.json.return_value = {
        "choices": [{"message": {"content": make_ai_json(5)}}]
    }
    mock_post.return_value = fake_response

    content = call_mistral_api("system prompt", "user prompt")

    assert "questions" in content
    mock_post.assert_called_once()
    request_body = mock_post.call_args.kwargs["json"]
    assert request_body["model"] == "test-model"
    assert request_body["response_format"] == {"type": "json_object"}


@patch(
    "app.exams.generate_exam.call_mistral_api.read_mistral_settings",
    return_value=("test-key", "test-model"),
)
@patch(
    "app.exams.generate_exam.call_mistral_api.httpx.post",
)
def test_call_mistral_api_rejects_invalid_key(mock_post, mock_settings):
    fake_response = MagicMock()
    fake_response.status_code = 401
    mock_post.return_value = fake_response

    with pytest.raises(HTTPException) as raised:
        call_mistral_api("system prompt", "user prompt")

    assert raised.value.status_code == 502


@patch(
    "app.exams.generate_exam.call_mistral_api.read_mistral_settings",
    return_value=("test-key", "test-model"),
)
@patch(
    "app.exams.generate_exam.call_mistral_api.httpx.post",
)
def test_call_mistral_api_rejects_rate_limit(mock_post, mock_settings):
    fake_response = MagicMock()
    fake_response.status_code = 429
    mock_post.return_value = fake_response

    with pytest.raises(HTTPException) as raised:
        call_mistral_api("system prompt", "user prompt")

    assert raised.value.status_code == 503


@patch(
    "app.exams.generate_exam.call_mistral_api.read_mistral_settings",
    return_value=("test-key", "test-model"),
)
@patch(
    "app.exams.generate_exam.call_mistral_api.httpx.post",
)
def test_call_mistral_api_handles_timeout(mock_post, mock_settings):
    mock_post.side_effect = httpx.TimeoutException("timeout")

    with pytest.raises(HTTPException) as raised:
        call_mistral_api("system prompt", "user prompt")

    assert raised.value.status_code == 504


@patch(
    "app.exams.generate_exam.call_mistral_api.read_mistral_settings",
    side_effect=RuntimeError("missing key"),
)
def test_call_mistral_api_handles_missing_settings(mock_settings):
    with pytest.raises(HTTPException) as raised:
        call_mistral_api("system prompt", "user prompt")

    assert raised.value.status_code == 503


@patch(
    "app.exams.generate_exam.call_mistral_api.read_mistral_settings",
    return_value=("test-key", "test-model"),
)
@patch(
    "app.exams.generate_exam.call_mistral_api.httpx.post",
)
def test_call_mistral_api_handles_unreadable_json(mock_post, mock_settings):
    fake_response = MagicMock()
    fake_response.status_code = 200
    fake_response.json.side_effect = ValueError("bad json")
    mock_post.return_value = fake_response

    with pytest.raises(HTTPException) as raised:
        call_mistral_api("system prompt", "user prompt")

    assert raised.value.status_code == 502


@patch(
    "app.exams.generate_exam.call_mistral_api.read_mistral_settings",
    return_value=("test-key", "test-model"),
)
@patch(
    "app.exams.generate_exam.call_mistral_api.httpx.post",
)
def test_call_mistral_api_rejects_empty_content(mock_post, mock_settings):
    fake_response = MagicMock()
    fake_response.status_code = 200
    fake_response.json.return_value = {
        "choices": [{"message": {"content": ""}}]
    }
    mock_post.return_value = fake_response

    with pytest.raises(HTTPException) as raised:
        call_mistral_api("system prompt", "user prompt")

    assert raised.value.status_code == 502


def test_parse_ai_response_returns_questions():
    questions = parse_ai_response(make_ai_json(5))

    assert len(questions) == 5


def test_parse_ai_response_removes_code_fence():
    fenced_json = "```json\n" + make_ai_json(5) + "\n```"

    questions = parse_ai_response(fenced_json)

    assert len(questions) == 5


def test_parse_ai_response_rejects_malformed_json():
    with pytest.raises(HTTPException) as raised:
        parse_ai_response("this is not json")

    assert raised.value.status_code == 502


def test_parse_ai_response_rejects_missing_questions_list():
    with pytest.raises(HTTPException) as raised:
        parse_ai_response('{"items": []}')

    assert raised.value.status_code == 502


def test_validate_ai_questions_accepts_valid_questions():
    questions = validate_ai_questions(make_ai_questions(5), 5, LECTURE_TEXT)

    assert len(questions) == 5
    assert questions[0]["correct_option"] == "A"
    assert "source_quote" not in questions[0]


def test_validate_ai_questions_rejects_wrong_count():
    with pytest.raises(HTTPException) as raised:
        validate_ai_questions(make_ai_questions(4), 5, LECTURE_TEXT)

    assert raised.value.status_code == 502


def test_validate_ai_questions_rejects_missing_option():
    questions = make_ai_questions(5)
    del questions[0]["option_c"]

    with pytest.raises(HTTPException) as raised:
        validate_ai_questions(questions, 5, LECTURE_TEXT)

    assert raised.value.status_code == 502


def test_validate_ai_questions_rejects_invalid_correct_option():
    questions = make_ai_questions(5)
    questions[0]["correct_option"] = "E"

    with pytest.raises(HTTPException) as raised:
        validate_ai_questions(questions, 5, LECTURE_TEXT)

    assert raised.value.status_code == 502


def test_validate_ai_questions_rejects_duplicate_questions():
    questions = make_ai_questions(5)
    questions[1]["question_text"] = questions[0]["question_text"]

    with pytest.raises(HTTPException) as raised:
        validate_ai_questions(questions, 5, LECTURE_TEXT)

    assert raised.value.status_code == 502


def test_validate_ai_questions_rejects_duplicate_options():
    questions = make_ai_questions(5)
    questions[0]["option_b"] = questions[0]["option_a"]

    with pytest.raises(HTTPException) as raised:
        validate_ai_questions(questions, 5, LECTURE_TEXT)

    assert raised.value.status_code == 502


def test_validate_ai_questions_rejects_ungrounded_question():
    questions = make_ai_questions(5)
    questions[0]["source_quote"] = "This quote is not in the lecture"

    with pytest.raises(HTTPException) as raised:
        validate_ai_questions(questions, 5, LECTURE_TEXT)

    assert raised.value.status_code == 502


def test_check_teacher_permission_blocks_non_owner():
    with patch(
        "app.exams.generate_exam.check_teacher_permission.get_lecture_or_404",
        return_value=make_lecture(),
    ):
        with patch(
            "app.exams.generate_exam.check_teacher_permission.get_course_or_404",
            return_value=make_course(),
        ):
            with patch(
                "app.exams.generate_exam.check_teacher_permission.check_course_owner",
                side_effect=HTTPException(status_code=403, detail="Forbidden"),
            ):
                with pytest.raises(HTTPException) as raised:
                    check_teacher_permission(
                        MagicMock(),
                        {"id": OTHER_TEACHER_ID},
                        LECTURE_ID,
                    )

    assert raised.value.status_code == 403


def test_save_exam_draft_saves_draft_status():
    saved_exam = make_exam_row()
    saved_questions = make_saved_question_rows(5)

    exams_query = MagicMock()
    exams_query.insert.return_value.execute.return_value = SimpleNamespace(
        data=[saved_exam]
    )

    questions_query = MagicMock()
    questions_query.insert.return_value.execute.return_value = SimpleNamespace(
        data=saved_questions
    )

    def get_table(name):
        if name == "exams":
            return exams_query

        return questions_query

    fake_client = MagicMock()
    fake_client.table.side_effect = get_table

    result = save_exam_draft(
        fake_client,
        make_lecture(),
        make_ai_questions(5),
        "medium",
        5,
    )

    assert result["status"] == "draft"

    inserted_exam = exams_query.insert.call_args.args[0]
    assert inserted_exam["status"] == "draft"
    assert "medium" in inserted_exam["description"]

    inserted_questions = questions_query.insert.call_args.args[0]
    assert len(inserted_questions) == 5
    assert inserted_questions[0]["order_number"] == 1
    assert inserted_questions[0]["points"] == 1
    assert "explanation" in inserted_questions[0]


def test_save_exam_draft_removes_exam_when_questions_fail():
    saved_exam = make_exam_row()

    exams_query = MagicMock()
    exams_query.insert.return_value.execute.return_value = SimpleNamespace(
        data=[saved_exam]
    )

    questions_query = MagicMock()
    questions_query.insert.return_value.execute.side_effect = APIError(
        {
            "code": "23505",
            "message": "duplicate key value",
            "details": None,
            "hint": None,
        }
    )

    def get_table(name):
        if name == "exams":
            return exams_query

        return questions_query

    fake_client = MagicMock()
    fake_client.table.side_effect = get_table

    with pytest.raises(HTTPException) as raised:
        save_exam_draft(
            fake_client,
            make_lecture(),
            make_ai_questions(5),
            "medium",
            5,
        )

    assert raised.value.status_code == 500
    exams_query.delete.return_value.eq.assert_called_once_with("id", EXAM_ID)


def test_get_exam_questions_returns_saved_rows():
    saved_questions = make_saved_question_rows(5)

    fake_client = MagicMock()
    query = (
        fake_client.table.return_value.select.return_value.eq.return_value.order.return_value
    )
    query.execute.return_value = SimpleNamespace(data=saved_questions)

    result = get_exam_questions(fake_client, EXAM_ID)

    assert len(result) == 5


def test_get_exam_questions_handles_database_error():
    fake_client = MagicMock()
    fake_client.table.return_value.select.return_value.eq.return_value.order.return_value.execute.side_effect = APIError(
        {
            "code": "42P01",
            "message": "relation does not exist",
            "details": None,
            "hint": None,
        }
    )

    with pytest.raises(HTTPException) as raised:
        get_exam_questions(fake_client, EXAM_ID)

    assert raised.value.status_code == 500


@patch(GET_EXAM_QUESTIONS, return_value=make_saved_question_rows(5))
@patch(SAVE_EXAM_DRAFT, return_value=make_exam_row())
@patch(CALL_MISTRAL, return_value=make_ai_json(5))
@patch(GET_LECTURE_TEXT, return_value=(1, LECTURE_TEXT, False))
@patch(CHECK_PERMISSION, return_value=(make_lecture(), make_course()))
def test_teacher_can_generate_exam(
    mock_check_permission,
    mock_get_lecture_text,
    mock_call_mistral,
    mock_save_exam_draft,
    mock_get_exam_questions,
):
    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 201
    body = response.json()
    assert body["exam_id"] == EXAM_ID
    assert body["status"] == "draft"
    assert body["difficulty"] == "medium"
    assert len(body["questions"]) == 5
    assert body["validation"]["status"] == "passed"
    assert body["validation"]["lecture_page_count"] == 1
    assert "test-key" not in response.text
    mock_call_mistral.assert_called_once()
    mock_save_exam_draft.assert_called_once()


@patch(CALL_MISTRAL)
def test_student_cannot_generate_exam(mock_call_mistral):
    fake_client = MagicMock()

    def deny_teacher():
        raise HTTPException(status_code=403, detail="Teacher access required")

    override_user(STUDENT_ID, fake_client)
    app.dependency_overrides[require_teacher] = deny_teacher

    try:
        response = client.post(
            f"/lectures/{LECTURE_ID}/generate-exam",
            json={"number_of_questions": 5, "difficulty": "medium"},
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 403
    mock_call_mistral.assert_not_called()


@patch(CALL_MISTRAL)
@patch(
    CHECK_PERMISSION,
    side_effect=HTTPException(status_code=403, detail="Forbidden"),
)
def test_other_teacher_cannot_generate_exam(mock_check_permission, mock_call_mistral):
    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 403
    mock_call_mistral.assert_not_called()


@patch(CALL_MISTRAL)
@patch(
    CHECK_PERMISSION,
    side_effect=HTTPException(status_code=404, detail="Lecture not found"),
)
def test_missing_lecture_returns_404(mock_check_permission, mock_call_mistral):
    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 404
    mock_call_mistral.assert_not_called()


@patch(CALL_MISTRAL)
def test_invalid_question_count_returns_422(mock_call_mistral):
    response = send_generation_request(
        {"number_of_questions": 7, "difficulty": "medium"}
    )

    assert response.status_code == 422
    mock_call_mistral.assert_not_called()


@patch(CALL_MISTRAL)
def test_invalid_difficulty_returns_422(mock_call_mistral):
    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "impossible"}
    )

    assert response.status_code == 422
    mock_call_mistral.assert_not_called()


@patch(CALL_MISTRAL)
@patch(
    GET_LECTURE_TEXT,
    side_effect=HTTPException(
        status_code=422,
        detail="No readable text found. The PDF may be scanned.",
    ),
)
@patch(CHECK_PERMISSION, return_value=(make_lecture(), make_course()))
def test_empty_lecture_text_returns_422(
    mock_check_permission,
    mock_get_lecture_text,
    mock_call_mistral,
):
    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 422
    mock_call_mistral.assert_not_called()


@patch(SAVE_EXAM_DRAFT)
@patch(
    CALL_MISTRAL,
    side_effect=HTTPException(
        status_code=503,
        detail="AI service rate limit reached. Please try again later",
    ),
)
@patch(GET_LECTURE_TEXT, return_value=(1, LECTURE_TEXT, False))
@patch(CHECK_PERMISSION, return_value=(make_lecture(), make_course()))
def test_mistral_failure_is_reported(
    mock_check_permission,
    mock_get_lecture_text,
    mock_call_mistral,
    mock_save_exam_draft,
):
    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 503
    mock_save_exam_draft.assert_not_called()


@patch(SAVE_EXAM_DRAFT)
@patch(CALL_MISTRAL, return_value="not json")
@patch(GET_LECTURE_TEXT, return_value=(1, LECTURE_TEXT, False))
@patch(CHECK_PERMISSION, return_value=(make_lecture(), make_course()))
def test_malformed_ai_json_is_rejected(
    mock_check_permission,
    mock_get_lecture_text,
    mock_call_mistral,
    mock_save_exam_draft,
):
    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 502
    mock_save_exam_draft.assert_not_called()


@patch(SAVE_EXAM_DRAFT)
@patch(CALL_MISTRAL)
@patch(GET_LECTURE_TEXT, return_value=(1, LECTURE_TEXT, False))
@patch(CHECK_PERMISSION, return_value=(make_lecture(), make_course()))
def test_invalid_answer_choice_is_rejected(
    mock_check_permission,
    mock_get_lecture_text,
    mock_call_mistral,
    mock_save_exam_draft,
):
    questions = make_ai_questions(5)
    questions[0]["correct_option"] = "E"
    mock_call_mistral.return_value = json.dumps({"questions": questions})

    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 502
    mock_save_exam_draft.assert_not_called()


@patch(SAVE_EXAM_DRAFT)
@patch(CALL_MISTRAL)
@patch(GET_LECTURE_TEXT, return_value=(1, LECTURE_TEXT, False))
@patch(CHECK_PERMISSION, return_value=(make_lecture(), make_course()))
def test_duplicate_questions_are_rejected(
    mock_check_permission,
    mock_get_lecture_text,
    mock_call_mistral,
    mock_save_exam_draft,
):
    questions = make_ai_questions(5)
    questions[1]["question_text"] = questions[0]["question_text"]
    mock_call_mistral.return_value = json.dumps({"questions": questions})

    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 502
    mock_save_exam_draft.assert_not_called()


@patch(SAVE_EXAM_DRAFT)
@patch(CALL_MISTRAL, return_value=make_ai_json(4))
@patch(GET_LECTURE_TEXT, return_value=(1, LECTURE_TEXT, False))
@patch(CHECK_PERMISSION, return_value=(make_lecture(), make_course()))
def test_incomplete_ai_question_count_is_rejected(
    mock_check_permission,
    mock_get_lecture_text,
    mock_call_mistral,
    mock_save_exam_draft,
):
    response = send_generation_request(
        {"number_of_questions": 5, "difficulty": "medium"}
    )

    assert response.status_code == 502
    mock_save_exam_draft.assert_not_called()


def test_openapi_includes_generate_exam_route():
    schema = client.get("/openapi.json").json()

    path = "/lectures/{lecture_id}/generate-exam"
    assert path in schema["paths"]
    assert schema["paths"][path]["post"]["security"] == [{"HTTPBearer": []}]


def test_swagger_ui_is_available():
    response = client.get("/docs")

    assert response.status_code == 200
