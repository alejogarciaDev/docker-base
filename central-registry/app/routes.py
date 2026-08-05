from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
import hashlib
from .database import get_db
from .models import RegisteredSchool
from . import models, schemas

def get_password_hash(password: str) -> str:
    return hashlib.sha256(password.encode('utf-8')).hexdigest()

def verify_password(plain_password: str, hashed_password: str) -> bool:
    return get_password_hash(plain_password) == hashed_password


def sync_yaml_config(school):
    if not school.config_file:
        return
    import os
    import yaml
    import shutil
    import urllib.request
    import json
    
    # Path relative to central-registry/app/routes.py
    # target is config/schools/{config_file}
    config_dir = os.path.join(os.path.dirname(__file__), "..", "..", "config", "schools")
    config_path = os.path.normpath(os.path.join(config_dir, school.config_file))
    
    if not os.path.exists(config_path):
        # copy default template
        default_path = os.path.join(os.path.dirname(__file__), "..", "..", "config", "school.default.yml")
        if os.path.exists(default_path):
            os.makedirs(os.path.dirname(config_path), exist_ok=True)
            shutil.copyfile(default_path, config_path)
            
    if os.path.exists(config_path):
        try:
            with open(config_path, "r", encoding="utf-8") as f:
                cfg_data = yaml.safe_load(f) or {}
        except Exception:
            cfg_data = {}
            
        if "school" not in cfg_data:
            cfg_data["school"] = {}
            
        cfg_data["school"]["name"] = school.name
        if school.short_name:
            cfg_data["school"]["short_name"] = school.short_name
        if school.slogan is not None:
            cfg_data["school"]["slogan"] = school.slogan
        if school.domain:
            cfg_data["school"]["domain"] = school.domain
        if school.logo_url is not None:
            cfg_data["school"]["logo"] = school.logo_url
        if school.primary_color:
            cfg_data["school"]["primary_color"] = school.primary_color
        if school.secondary_color:
            cfg_data["school"]["secondary_color"] = school.secondary_color
        if school.address is not None:
            cfg_data["school"]["address"] = school.address
        if school.phone is not None:
            cfg_data["school"]["phone"] = school.phone
        if school.email is not None:
            cfg_data["school"]["email"] = school.email
            
        if school.modules_enabled is not None:
            if "modules" not in cfg_data["school"]:
                cfg_data["school"]["modules"] = {}
            for k, v in school.modules_enabled.items():
                cfg_data["school"]["modules"][k] = v
                
        try:
            with open(config_path, "w", encoding="utf-8") as f:
                yaml.safe_dump(cfg_data, f, allow_unicode=True, default_flow_style=False)
        except Exception as e:
            print(f"Error writing school config to file: {e}")
            
        # Hot-reload the school backend
        if school.api_url:
            try:
                reload_url = f"{school.api_url.rstrip('/')}/school/config/reload"
                req = urllib.request.Request(reload_url, method="POST")
                with urllib.request.urlopen(req, timeout=1.5) as resp:
                    pass
            except Exception as e:
                print(f"Failed to trigger hot-reload for {school.name}: {e}")

router = APIRouter(prefix="/api/v1/schools", tags=["Schools Registry"])

@router.get("/", response_model=list[schemas.SchoolListOut])
def list_schools(active_only: bool = Query(True), db: Session = Depends(get_db)):
    query = db.query(RegisteredSchool)
    if active_only:
        query = query.filter(RegisteredSchool.is_active == True)
    return query.order_by(RegisteredSchool.name).all()

@router.get("/{school_id}", response_model=schemas.SchoolOut)
def get_school(school_id: int, db: Session = Depends(get_db)):
    school = db.query(RegisteredSchool).filter(RegisteredSchool.id == school_id).first()
    if not school:
        raise HTTPException(status_code=404, detail="Escuela no encontrada")
    return school

@router.get("/by-domain/{domain}", response_model=schemas.SchoolOut)
def get_school_by_domain(domain: str, db: Session = Depends(get_db)):
    school = db.query(RegisteredSchool).filter(RegisteredSchool.domain == domain).first()
    if not school:
        raise HTTPException(status_code=404, detail="Escuela no encontrada para ese dominio")
    return school

@router.post("/", response_model=schemas.SchoolOut, status_code=201)
def create_school(data: schemas.SchoolCreate, db: Session = Depends(get_db)):
    existing = db.query(RegisteredSchool).filter(RegisteredSchool.domain == data.domain).first()
    if existing:
        raise HTTPException(status_code=400, detail=f"Ya existe escuela con dominio {data.domain}")
    school = RegisteredSchool(**data.model_dump())
    db.add(school)
    db.commit()
    db.refresh(school)
    sync_yaml_config(school)
    return school

@router.put("/{school_id}", response_model=schemas.SchoolOut)
def update_school(school_id: int, data: schemas.SchoolUpdate, db: Session = Depends(get_db)):
    school = db.query(RegisteredSchool).filter(RegisteredSchool.id == school_id).first()
    if not school:
        raise HTTPException(status_code=404, detail="Escuela no encontrada")
    for key, value in data.model_dump(exclude_unset=True).items():
        setattr(school, key, value)
    db.commit()
    db.refresh(school)
    sync_yaml_config(school)
    return school

@router.delete("/{school_id}", status_code=204)
def delete_school(school_id: int, db: Session = Depends(get_db)):
    school = db.query(RegisteredSchool).filter(RegisteredSchool.id == school_id).first()
    if not school:
        raise HTTPException(status_code=404, detail="Escuela no encontrada")
    db.delete(school)
    db.commit()

@router.post("/users", response_model=schemas.CentralUserOut, status_code=201)
def create_central_user(data: schemas.CentralUserCreate, db: Session = Depends(get_db)):
    existing = db.query(models.CentralUser).filter(models.CentralUser.email == data.email).first()
    if existing:
        raise HTTPException(status_code=400, detail="El email ya está registrado")
    user = models.CentralUser(
        email=data.email,
        password_hash=get_password_hash(data.password),
        name=data.name,
        role=data.role,
        school_id=data.school_id,
        is_active=True
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return user

@router.post("/auth/login-central", response_model=schemas.CentralLoginOut)
def login_central(data: schemas.CentralLoginInput, db: Session = Depends(get_db)):
    user = db.query(models.CentralUser).filter(models.CentralUser.email == data.email).first()
    if not user:
        raise HTTPException(status_code=400, detail="Credenciales incorrectas")
    if not verify_password(data.password, user.password_hash):
        raise HTTPException(status_code=400, detail="Credenciales incorrectas")
    school = None
    if user.school_id:
        school = db.query(models.RegisteredSchool).filter(models.RegisteredSchool.id == user.school_id).first()
    access_token = f"central_token_{user.id}_{user.email}"
    return {
        "access_token": access_token,
        "token_type": "bearer",
        "user": user,
        "school": school
    }

student_router = APIRouter(prefix="/api/v1/students", tags=["Students Registry"])

@student_router.post("/", response_model=schemas.StudentCoreOut, status_code=201)
def create_student(data: schemas.StudentCoreCreate, db: Session = Depends(get_db)):
    existing = db.query(models.StudentCore).filter(models.StudentCore.dni == data.dni).first()
    if existing:
        raise HTTPException(status_code=400, detail="El DNI ya está registrado")
    student = models.StudentCore(**data.model_dump())
    db.add(student)
    db.commit()
    db.refresh(student)
    return student

@student_router.get("/{dni}", response_model=schemas.StudentCoreOut)
def get_student_by_dni(dni: str, db: Session = Depends(get_db)):
    student = db.query(models.StudentCore).filter(models.StudentCore.dni == dni).first()
    if not student:
        raise HTTPException(status_code=404, detail="Alumno no encontrado")
    return student

@student_router.post("/{student_id}/trajectory", response_model=schemas.AcademicTrajectoryOut, status_code=201)
def add_trajectory(student_id: int, data: schemas.AcademicTrajectoryCreate, db: Session = Depends(get_db)):
    if data.student_id != student_id:
        raise HTTPException(status_code=400, detail="Mismatch in student_id")
    trajectory = models.AcademicTrajectory(**data.model_dump())
    db.add(trajectory)
    db.commit()
    db.refresh(trajectory)
    return trajectory

@student_router.get("/{student_id}/trajectory", response_model=list[schemas.AcademicTrajectoryOut])
def get_trajectory(student_id: int, db: Session = Depends(get_db)):
    trajectories = db.query(models.AcademicTrajectory).filter(models.AcademicTrajectory.student_id == student_id).all()
    return trajectories

@student_router.post("/transfers", response_model=schemas.TransferRequestOut, status_code=201)
def create_transfer_request(data: schemas.TransferRequestCreate, db: Session = Depends(get_db)):
    transfer = models.TransferRequest(**data.model_dump())
    db.add(transfer)
    db.commit()
    db.refresh(transfer)
    return transfer

@student_router.get("/transfers/school/{school_id}", response_model=list[schemas.TransferRequestOut])
def get_school_transfers(school_id: int, db: Session = Depends(get_db)):
    transfers = db.query(models.TransferRequest).filter(
        (models.TransferRequest.from_school_id == school_id) | 
        (models.TransferRequest.to_school_id == school_id)
    ).all()
    return transfers
