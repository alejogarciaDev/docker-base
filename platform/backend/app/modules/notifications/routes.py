from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from app.core.database import get_db
from app.core.security import get_current_user_db
from .models import Notification

router = APIRouter(prefix="/notifications", tags=["Notificaciones"])

@router.get("/")
def list_notifications(db: Session = Depends(get_db), user=Depends(get_current_user_db)):
    return db.query(Notification).filter(Notification.user_id == user.id).order_by(Notification.created_at.desc()).all()

@router.get("/count")
def count_unread(db: Session = Depends(get_db), user=Depends(get_current_user_db)):
    count = db.query(Notification).filter(Notification.user_id == user.id, Notification.read == False).count()
    return {"unread": count}

@router.post("/{notif_id}/read")
def mark_read(notif_id: int, db: Session = Depends(get_db)):
    notif = db.query(Notification).filter(Notification.id == notif_id).first()
    if notif: notif.read = True; db.commit()
    return {"status": "ok"}
