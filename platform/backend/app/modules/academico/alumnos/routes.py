from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func
from sqlalchemy.orm import Session
from app.core.database import get_db
from .models import Alumno, AlumnoHistorial
from pydantic import BaseModel
from typing import Optional

router = APIRouter(prefix="/alumnos", tags=["Académico - Alumnos"])

class HistorialCreate(BaseModel):
    anio: str; curso: str; repitio: bool = False; observaciones: Optional[str] = None

class AlumnoCreate(BaseModel):
    dni: str; nombre: str; apellido: str; folio: Optional[str] = None; legajo: Optional[str] = None
    historial: list[HistorialCreate] = []

@router.get("/")
def list_alumnos(anio: Optional[str] = None, tipo: Optional[str] = None, db: Session = Depends(get_db)):
    query = db.query(Alumno)
    
    if anio:
        if tipo == "egresado":
            query = query.filter(Alumno.estado == "Egresado").join(Alumno.historial).filter(AlumnoHistorial.anio == anio)
        elif tipo == "ingresante":
            min_sub = db.query(
                AlumnoHistorial.alumno_id,
                func.min(AlumnoHistorial.anio).label("min_anio")
            ).group_by(AlumnoHistorial.alumno_id).subquery()
            query = query.join(min_sub, Alumno.id == min_sub.c.alumno_id).filter(min_sub.c.min_anio == anio)
        else:
            query = query.join(Alumno.historial).filter(AlumnoHistorial.anio == anio)
    else:
        if tipo == "egresado":
            query = query.filter(Alumno.estado == "Egresado")
        elif tipo == "ingresante":
            # If no year is specified, we can define ingresantes as those whose min_anio is the current year,
            # or just those who have only 1 year. Let's do min_anio of any year, which is just all students but grouped.
            pass

    return query.distinct().all()

@router.get("/{dni}")
def get_alumno(dni: str, db: Session = Depends(get_db)):
    return db.query(Alumno).filter(Alumno.dni == dni).first()

@router.post("/")
def create_alumno(data: AlumnoCreate, db: Session = Depends(get_db)):
    alumno = Alumno(dni=data.dni, nombre=data.nombre, apellido=data.apellido, folio=data.folio, legajo=data.legajo)
    db.add(alumno); db.flush()
    for h in data.historial:
        db.add(AlumnoHistorial(alumno_id=alumno.id, anio=h.anio, curso=h.curso, repitio=h.repitio, observaciones=h.observaciones))
    db.commit(); db.refresh(alumno)
    return alumno

class AlumnoUpdate(BaseModel):
    dni: Optional[str] = None
    nombre: Optional[str] = None
    apellido: Optional[str] = None
    folio: Optional[str] = None
    legajo: Optional[str] = None
    historial: Optional[list[HistorialCreate]] = None

@router.put("/{alumno_id}")
def update_alumno(alumno_id: int, data: AlumnoUpdate, db: Session = Depends(get_db)):
    alumno = db.query(Alumno).filter(Alumno.id == alumno_id).first()
    if not alumno:
        return {"error": "Alumno no encontrado"}
    if data.dni is not None:
        alumno.dni = data.dni
    if data.nombre is not None:
        alumno.nombre = data.nombre
    if data.apellido is not None:
        alumno.apellido = data.apellido
    if data.folio is not None:
        alumno.folio = data.folio
    if data.legajo is not None:
        alumno.legajo = data.legajo
    if data.historial is not None:
        db.query(AlumnoHistorial).filter(AlumnoHistorial.alumno_id == alumno.id).delete()
        for h in data.historial:
            db.add(AlumnoHistorial(alumno_id=alumno.id, anio=h.anio, curso=h.curso, repitio=h.repitio, observaciones=h.observaciones))
    db.commit()
    db.refresh(alumno)
    return alumno

@router.delete("/{alumno_id}")
def delete_alumno(alumno_id: int, db: Session = Depends(get_db)):
    alumno = db.query(Alumno).filter(Alumno.id == alumno_id).first()
    if alumno: db.delete(alumno); db.commit()
    return {"status": "ok"}

class AsignarCursoRequest(BaseModel):
    curso: str
    anio_lectivo: Optional[str] = "2026"

@router.post("/{alumno_id}/asignar-curso")
def asignar_curso(alumno_id: int, req: AsignarCursoRequest, db: Session = Depends(get_db)):
    alumno = db.query(Alumno).filter(Alumno.id == alumno_id).first()
    if not alumno:
        raise HTTPException(status_code=404, detail="Alumno no encontrado")
    
    # We update or insert historial for the specified academic year
    hist = db.query(AlumnoHistorial).filter(
        AlumnoHistorial.alumno_id == alumno_id,
        AlumnoHistorial.anio == req.anio_lectivo
    ).first()
    
    if hist:
        hist.curso = req.curso
    else:
        hist = AlumnoHistorial(
            alumno_id=alumno_id,
            anio=req.anio_lectivo,
            curso=req.curso
        )
        db.add(hist)
    db.commit()
    return {"status": "ok", "curso": req.curso}

class GrupoTallerRequest(BaseModel):
    grupo_taller: Optional[str] = None

@router.post("/{alumno_id}/grupo-taller")
def set_grupo_taller(alumno_id: int, req: GrupoTallerRequest, db: Session = Depends(get_db)):
    alumno = db.query(Alumno).filter(Alumno.id == alumno_id).first()
    if not alumno:
        raise HTTPException(status_code=404, detail="Alumno no encontrado")
    alumno.grupo_taller = req.grupo_taller
    db.commit()
    return {"status": "ok", "grupo_taller": req.grupo_taller}
