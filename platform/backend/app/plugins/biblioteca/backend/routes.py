from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy.orm import Session
from app.core.database import get_db
from .models import Libro, PrestamoLibro
from pydantic import BaseModel
from typing import Optional
from datetime import datetime

router = APIRouter(prefix="/biblioteca", tags=["Biblioteca"])

class LibroCreate(BaseModel):
    titulo: str
    autor: str
    isbn: Optional[str] = None
    editorial: Optional[str] = None
    copias_totales: int = 1

class AgregarCopiasData(BaseModel):
    cantidad: int

class PrestamoCreate(BaseModel):
    libro_id: int
    user_id: int

@router.get("/libros")
def listar_libros(db: Session = Depends(get_db)):
    return db.query(Libro).all()

@router.post("/libros")
def crear_libro(data: LibroCreate, db: Session = Depends(get_db)):
    if data.isbn:
        existing = db.query(Libro).filter(Libro.isbn == data.isbn).first()
        if existing:
            raise HTTPException(status_code=400, detail="Ya existe un libro con ese ISBN")
    
    libro = Libro(
        titulo=data.titulo,
        autor=data.autor,
        isbn=data.isbn,
        editorial=data.editorial,
        copias_totales=data.copias_totales,
        copias_disponibles=data.copias_totales
    )
    db.add(libro)
    db.commit()
    db.refresh(libro)
    return libro

@router.get("/prestamos")
def listar_prestamos(db: Session = Depends(get_db)):
    prestamos = db.query(PrestamoLibro).all()
    res = []
    for p in prestamos:
        res.append({
            "id": p.id,
            "libro_id": p.libro_id,
            "libro_titulo": p.libro.titulo if p.libro else "Desconocido",
            "libro_autor": p.libro.autor if p.libro else "Desconocido",
            "user_id": p.user_id,
            "user_name": p.user.name if p.user else "Desconocido",
            "fecha_prestamo": p.fecha_prestamo,
            "fecha_devolucion": p.fecha_devolucion,
            "devuelto": p.devuelto
        })
    return res

@router.get("/prestamos/mis-prestamos")
def mis_prestamos(request: Request, db: Session = Depends(get_db)):
    """Devuelve los préstamos del usuario autenticado (user_id viene del request state)."""
    user_id = getattr(request.state, "user_id", None)
    if user_id is None:
        raise HTTPException(status_code=401, detail="No autenticado")
    prestamos = db.query(PrestamoLibro).filter(PrestamoLibro.user_id == user_id).all()
    res = []
    for p in prestamos:
        res.append({
            "id": p.id,
            "libro_id": p.libro_id,
            "libro_titulo": p.libro.titulo if p.libro else "Desconocido",
            "libro_autor": p.libro.autor if p.libro else "Desconocido",
            "user_id": p.user_id,
            "fecha_prestamo": p.fecha_prestamo,
            "fecha_devolucion": p.fecha_devolucion,
            "devuelto": p.devuelto
        })
    return res

@router.post("/prestamos")
def crear_prestamo(data: PrestamoCreate, db: Session = Depends(get_db)):
    libro = db.query(Libro).filter(Libro.id == data.libro_id).first()
    if not libro:
        raise HTTPException(status_code=404, detail="Libro no encontrado")
    if libro.copias_disponibles <= 0:
        raise HTTPException(status_code=400, detail="No hay copias disponibles de este libro")
    
    libro.copias_disponibles -= 1
    
    prestamo = PrestamoLibro(
        libro_id=data.libro_id,
        user_id=data.user_id,
        fecha_prestamo=datetime.now().strftime("%Y-%m-%d"),
        devuelto=False
    )
    db.add(prestamo)
    db.commit()
    db.refresh(prestamo)
    return prestamo

@router.post("/prestamos/{prestamo_id}/devolver")
def devolver_prestamo(prestamo_id: int, db: Session = Depends(get_db)):
    prestamo = db.query(PrestamoLibro).filter(PrestamoLibro.id == prestamo_id).first()
    if not prestamo:
        raise HTTPException(status_code=404, detail="Préstamo no encontrado")
    if prestamo.devuelto:
        raise HTTPException(status_code=400, detail="Este préstamo ya fue devuelto")
    
    prestamo.devuelto = True
    prestamo.fecha_devolucion = datetime.now().strftime("%Y-%m-%d")
    
    libro = db.query(Libro).filter(Libro.id == prestamo.libro_id).first()
    if libro:
        libro.copias_disponibles = min(libro.copias_disponibles + 1, libro.copias_totales)
        
    db.commit()
    return {"status": "ok", "message": "Libro devuelto con éxito"}

@router.put("/libros/{libro_id}/agregar-copias")
def agregar_copias(libro_id: int, data: AgregarCopiasData, db: Session = Depends(get_db)):
    """Agrega más copias a un libro existente."""
    libro = db.query(Libro).filter(Libro.id == libro_id).first()
    if not libro:
        raise HTTPException(status_code=404, detail="Libro no encontrado")
    if data.cantidad <= 0:
        raise HTTPException(status_code=400, detail="La cantidad debe ser mayor a 0")
    libro.copias_totales += data.cantidad
    libro.copias_disponibles += data.cantidad
    db.commit()
    db.refresh(libro)
    return libro
