from datetime import datetime
from typing import Literal
from pydantic import BaseModel, Field


class RegisterIn(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    contact: str = Field(min_length=5, max_length=120)
    password: str = Field(min_length=6, max_length=72)
    role: Literal["elderly", "caregiver", "doctor"]


class LoginIn(BaseModel):
    contact: str
    password: str


class OtpVerifyIn(BaseModel):
    contact: str
    code: str = Field(min_length=4, max_length=6)


class ContactIn(BaseModel):
    contact: str


class MessageOut(BaseModel):
    message: str
    dev_otp: str | None = None


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    role: str


class UserOut(BaseModel):
    id: int
    full_name: str
    contact: str
    role: str
    is_verified: bool

    model_config = {"from_attributes": True}


class ElderProfileIn(BaseModel):
    emergency_name: str | None = None
    emergency_phone: str | None = None
    emergency_relation: str | None = None
    language: str | None = None
    large_font: bool = False
    high_contrast: bool = False


class ElderProfileOut(ElderProfileIn):
    model_config = {"from_attributes": True}


class VitalIn(BaseModel):
    heart_rate: int = Field(ge=20, le=250)
    spo2: int = Field(ge=50, le=100)
    temperature: float = Field(ge=30, le=45)


class VitalOut(BaseModel):
    id: int
    heart_rate: int
    spo2: int
    temperature: float
    created_at: datetime
    status: str  # normal | warning | critical

class AlertOut(BaseModel):
    id: int
    type: str
    severity: str
    message: str
    status: str
    created_at: datetime

    model_config = {"from_attributes": True}

class LinkJoinIn(BaseModel):
    code: str = Field(min_length=4, max_length=10)


class LinkedElderOut(BaseModel):
    id: int
    full_name: str
    latest: VitalOut | None = None
    recent_alerts: list[AlertOut] = []