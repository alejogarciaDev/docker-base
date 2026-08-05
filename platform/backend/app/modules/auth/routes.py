from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from pydantic import BaseModel
from fastapi.security import OAuth2PasswordRequestForm
from app.core.database import get_db
from app.core.security import create_access_token, get_current_user_db
from app.core.school_config import get_school_config

router = APIRouter(prefix="/auth", tags=["Auth"])

class LoginRequest(BaseModel):
    email: str
    password: str

@router.post("/login")
def login(data: LoginRequest, db: Session = Depends(get_db)):
    from app.modules.users.users.service import get_user_by_email
    user = None
    if data.email.isdigit():
        from app.modules.academico.alumnos.models import Alumno
        alumno = db.query(Alumno).filter(Alumno.dni == data.email).first()
        if alumno and alumno.user:
            user = alumno.user
    if not user:
        user = get_user_by_email(db, data.email)
    if not user:
        raise HTTPException(status_code=401, detail="Usuario no encontrado")
    if user.password != data.password:
        raise HTTPException(status_code=401, detail="Contraseña incorrecta")
    role_name = user.role.name if user.role else None
    token = create_access_token({"sub": str(user.id), "role": user.role_id, "role_name": role_name})
    return {
        "access_token": token,
        "token_type": "bearer",
        "user": {
            "id": user.id,
            "name": user.name,
            "email": user.email,
            "role": user.role_id,
            "role_name": role_name,
            "dni": user.dni,
            "domicilio": user.domicilio,
            "fecha_nacimiento": user.fecha_nacimiento,
            "accepted_terms": user.accepted_terms
        }
    }

@router.post("/token")
def login_token(form_data: OAuth2PasswordRequestForm = Depends(), db: Session = Depends(get_db)):
    from app.modules.users.users.service import get_user_by_email
    user = None
    if form_data.username.isdigit():
        from app.modules.academico.alumnos.models import Alumno
        alumno = db.query(Alumno).filter(Alumno.dni == form_data.username).first()
        if alumno and alumno.user:
            user = alumno.user
    if not user:
        user = get_user_by_email(db, form_data.username)
    if not user:
        raise HTTPException(status_code=401, detail="Usuario no encontrado")
    if user.password != form_data.password:
        raise HTTPException(status_code=401, detail="Contraseña incorrecta")
    role_name = user.role.name if user.role else None
    token = create_access_token({"sub": str(user.id), "role": user.role_id, "role_name": role_name})
    return {"access_token": token, "token_type": "bearer"}

@router.get("/mis-dashboards")
def mis_dashboards(user=Depends(get_current_user_db)):
    cfg = get_school_config()
    allowed_dashboards = []
    user_role_name = user.role.name if getattr(user, "role", None) else ""
    user_permissions = [p.name for p in user.permissions] if hasattr(user, "permissions") else []

    for d in cfg.dashboards:
        if user_role_name in d.get("roles", []) or f"dashboard:{d['id']}" in user_permissions:
            allowed_dashboards.append(d)
            
    return allowed_dashboards

@router.get("/me")
def get_me(user=Depends(get_current_user_db)):
    role_name = user.role.name if user.role else None
    return {
        "id": user.id,
        "name": user.name,
        "email": user.email,
        "role_id": user.role_id,
        "role_name": role_name,
        "dni": user.dni,
        "domicilio": user.domicilio,
        "fecha_nacimiento": user.fecha_nacimiento,
        "accepted_terms": user.accepted_terms
    }

class UpdateProfileRequest(BaseModel):
    dni: str
    domicilio: str
    fecha_nacimiento: str
    accepted_terms: bool

@router.put("/me/profile")
def update_my_profile(data: UpdateProfileRequest, db: Session = Depends(get_db), user=Depends(get_current_user_db)):
    user.dni = data.dni
    user.domicilio = data.domicilio
    user.fecha_nacimiento = data.fecha_nacimiento
    user.accepted_terms = data.accepted_terms
    
    # Sincronizar DNI con Alumno si corresponde
    if user.role and user.role.name == "alumno":
        from app.modules.academico.alumnos.models import Alumno
        alumno = db.query(Alumno).filter(Alumno.user_id == user.id).first()
        if not alumno:
            alumno = Alumno(
                dni=data.dni,
                user_id=user.id,
                nombre=user.name.split(" ")[0] if " " in user.name else user.name,
                apellido=user.name.split(" ")[1] if " " in user.name else ""
            )
            db.add(alumno)
        else:
            alumno.dni = data.dni
            
    # Sincronizar DNI con Profesor si corresponde
    elif user.role and user.role.name == "profesor":
        from app.modules.profesores.models import Profesor
        profesor = db.query(Profesor).filter(Profesor.user_id == user.id).first()
        if not profesor:
            parts = user.name.split(" ", 1)
            profesor = Profesor(
                dni=data.dni,
                nombre=parts[0],
                apellido=parts[1] if len(parts) > 1 else "Docente",
                user_id=user.id,
                tipo="aula"
            )
            db.add(profesor)
        else:
            profesor.dni = data.dni
            
    db.commit()
    db.refresh(user)
    
    role_name = user.role.name if user.role else None
    return {
        "id": user.id,
        "name": user.name,
        "email": user.email,
        "role_id": user.role_id,
        "role_name": role_name,
        "dni": user.dni,
        "domicilio": user.domicilio,
        "fecha_nacimiento": user.fecha_nacimiento,
        "accepted_terms": user.accepted_terms
    }

class ChangePasswordRequest(BaseModel):
    current_password: str
    new_password: str

@router.put("/me/change-password")
def change_password(data: ChangePasswordRequest, db: Session = Depends(get_db), user=Depends(get_current_user_db)):
    if user.password != data.current_password:
        raise HTTPException(status_code=400, detail="La contraseña actual es incorrecta")
    user.password = data.new_password
    db.commit()
    return {"status": "ok", "message": "Contraseña actualizada con éxito"}
