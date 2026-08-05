from pydantic import BaseModel
from typing import Optional, List
from datetime import datetime, date

class SchoolCreate(BaseModel):
    name: str
    short_name: Optional[str] = None
    slogan: Optional[str] = None
    domain: str
    school_type: Optional[str] = "Tecnica"
    logo_url: Optional[str] = None
    primary_color: Optional[str] = "#1a3a5c"
    secondary_color: Optional[str] = "#e67e22"
    address: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    contact_name: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    modules_enabled: Optional[dict] = None
    notes: Optional[str] = None
    config_file: Optional[str] = None

class SchoolUpdate(BaseModel):
    name: Optional[str] = None
    short_name: Optional[str] = None
    slogan: Optional[str] = None
    domain: Optional[str] = None
    school_type: Optional[str] = None
    logo_url: Optional[str] = None
    primary_color: Optional[str] = None
    secondary_color: Optional[str] = None
    address: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    is_active: Optional[bool] = None
    is_verified: Optional[bool] = None
    modules_enabled: Optional[dict] = None
    server_url: Optional[str] = None
    api_url: Optional[str] = None
    campus_url: Optional[str] = None
    contact_name: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    notes: Optional[str] = None
    config_file: Optional[str] = None

class SchoolOut(BaseModel):
    id: int
    name: str
    short_name: Optional[str] = None
    slogan: Optional[str] = None
    domain: str
    school_type: str
    logo_url: Optional[str] = None
    primary_color: str
    secondary_color: str
    address: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[str] = None
    is_active: bool
    is_verified: bool
    modules_enabled: Optional[dict] = None
    server_url: Optional[str] = None
    api_url: Optional[str] = None
    campus_url: Optional[str] = None
    config_file: Optional[str] = None
    created_at: datetime
    updated_at: datetime
    class Config:
        from_attributes = True

class SchoolListOut(BaseModel):
    id: int
    name: str
    short_name: Optional[str] = None
    domain: str
    school_type: str
    logo_url: Optional[str] = None
    primary_color: str
    secondary_color: str
    is_active: bool
    is_verified: bool
    created_at: datetime
    class Config:
        from_attributes = True

class CentralUserCreate(BaseModel):
    email: str
    password: str
    name: str
    role: Optional[str] = "admin"
    school_id: Optional[int] = None

class CentralUserOut(BaseModel):
    id: int
    email: str
    name: str
    role: str
    school_id: Optional[int] = None
    is_active: bool
    created_at: datetime
    class Config:
        from_attributes = True

class CentralLoginInput(BaseModel):
    email: str
    password: str

class CentralLoginOut(BaseModel):
    access_token: str
    token_type: str
    user: CentralUserOut
    school: Optional[SchoolOut] = None

class StudentCoreCreate(BaseModel):
    dni: str
    first_name: str
    last_name: str
    date_of_birth: Optional[date] = None
    address: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None

class StudentCoreUpdate(BaseModel):
    first_name: Optional[str] = None
    last_name: Optional[str] = None
    date_of_birth: Optional[date] = None
    address: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    is_profile_complete: Optional[bool] = None

class StudentCoreOut(BaseModel):
    id: int
    dni: str
    first_name: str
    last_name: str
    date_of_birth: Optional[date] = None
    address: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    is_profile_complete: bool
    created_at: datetime
    updated_at: datetime
    class Config:
        from_attributes = True

class AcademicTrajectoryCreate(BaseModel):
    student_id: int
    school_id: int
    academic_year: str
    status: Optional[str] = "Inscrito"

class AcademicTrajectoryOut(BaseModel):
    id: int
    student_id: int
    school_id: int
    academic_year: str
    status: str
    enrollment_date: date
    completion_date: Optional[date] = None
    class Config:
        from_attributes = True

class TransferRequestCreate(BaseModel):
    student_id: int
    from_school_id: int
    to_school_id: int
    transfer_reason: Optional[str] = None

class TransferRequestOut(BaseModel):
    id: int
    student_id: int
    from_school_id: int
    to_school_id: int
    request_date: datetime
    status: str
    transfer_reason: Optional[str] = None
    approved_by_id: Optional[int] = None
    class Config:
        from_attributes = True
