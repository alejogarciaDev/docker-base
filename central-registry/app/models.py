from sqlalchemy import Column, Integer, String, Boolean, DateTime, Text, JSON, ForeignKey, Date
from datetime import datetime
from .database import Base

class RegisteredSchool(Base):
    __tablename__ = "registered_schools"
    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(200), nullable=False)
    short_name = Column(String(100), nullable=True)
    slogan = Column(String(300), nullable=True)
    domain = Column(String(200), unique=True, index=True, nullable=False)
    school_type = Column(String(50), default="Tecnica") # e.g. "Tecnica", "Normal"
    logo_url = Column(String(500), nullable=True)
    primary_color = Column(String(7), default="#1a3a5c")
    secondary_color = Column(String(7), default="#e67e22")
    address = Column(String(300), nullable=True)
    phone = Column(String(50), nullable=True)
    email = Column(String(200), nullable=True)
    is_active = Column(Boolean, default=True)
    is_verified = Column(Boolean, default=False)
    modules_enabled = Column(JSON, nullable=True)
    config_file = Column(String(200), nullable=True)
    deployment_type = Column(String(50), default="docker")
    server_url = Column(String(500), nullable=True)
    api_url = Column(String(500), nullable=True)
    campus_url = Column(String(500), nullable=True)
    contact_name = Column(String(200), nullable=True)
    contact_email = Column(String(200), nullable=True)
    contact_phone = Column(String(50), nullable=True)
    notes = Column(Text, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

class CentralUser(Base):
    __tablename__ = "central_users"
    id = Column(Integer, primary_key=True, index=True)
    email = Column(String(200), unique=True, index=True, nullable=False)
    password_hash = Column(String(300), nullable=False)
    name = Column(String(200), nullable=False)
    role = Column(String(100), default="admin")
    school_id = Column(Integer, nullable=True)
    is_active = Column(Boolean, default=True)
    created_at = Column(DateTime, default=datetime.utcnow)

class StudentCore(Base):
    __tablename__ = "student_core"
    id = Column(Integer, primary_key=True, index=True)
    dni = Column(String(20), unique=True, index=True, nullable=False)
    first_name = Column(String(100), nullable=False)
    last_name = Column(String(100), nullable=False)
    date_of_birth = Column(Date, nullable=True)
    address = Column(String(300), nullable=True)
    contact_email = Column(String(200), nullable=True)
    contact_phone = Column(String(50), nullable=True)
    is_profile_complete = Column(Boolean, default=False)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

class AcademicTrajectory(Base):
    __tablename__ = "academic_trajectory"
    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("student_core.id"), nullable=False)
    school_id = Column(Integer, ForeignKey("registered_schools.id"), nullable=False)
    academic_year = Column(String(20), nullable=False) # e.g. "2026"
    status = Column(String(50), default="Inscrito") # Inscrito, Aprobado, Traspasado, Abandonó
    enrollment_date = Column(Date, default=datetime.utcnow)
    completion_date = Column(Date, nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

class TransferRequest(Base):
    __tablename__ = "transfer_requests"
    id = Column(Integer, primary_key=True, index=True)
    student_id = Column(Integer, ForeignKey("student_core.id"), nullable=False)
    from_school_id = Column(Integer, ForeignKey("registered_schools.id"), nullable=False)
    to_school_id = Column(Integer, ForeignKey("registered_schools.id"), nullable=False)
    request_date = Column(DateTime, default=datetime.utcnow)
    status = Column(String(50), default="Pendiente") # Pendiente, Aprobado, Rechazado
    transfer_reason = Column(Text, nullable=True)
    approved_by_id = Column(Integer, ForeignKey("central_users.id"), nullable=True)
    created_at = Column(DateTime, default=datetime.utcnow)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)
