
from datetime import datetime

from pydantic import BaseModel, Field


class CourseCreate(BaseModel):

    title: str = Field(min_length=1, max_length=200)
    description: str = Field(default="", max_length=2000)


class CourseUpdate(BaseModel):

    title: str | None = Field(default=None, min_length=1, max_length=200)
    description: str | None = Field(default=None, max_length=2000)


class CourseResponse(BaseModel):

    id: str
    teacher_id: str
    title: str
    description: str
    created_at: datetime | None = None
    updated_at: datetime | None = None


