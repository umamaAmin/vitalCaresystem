from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..deps import current_user
from ..models import Alert, User
from ..schemas import AlertOut

router = APIRouter(prefix="/alerts", tags=["alerts"])


@router.post("/sos", response_model=AlertOut, status_code=201)
def send_sos(user: User = Depends(current_user),
             db: Session = Depends(get_db)):
    if user.role != "elderly":
        raise HTTPException(403, "Only elderly users can send SOS")
    alert = Alert(elder_id=user.id, type="sos", severity="critical",
                  message=f"SOS pressed by {user.full_name}")
    db.add(alert)
    db.commit()
    db.refresh(alert)
    return alert


@router.get("/mine", response_model=list[AlertOut])
def my_alerts(limit: int = Query(20, ge=1, le=100),
              user: User = Depends(current_user),
              db: Session = Depends(get_db)):
    rows = db.scalars(select(Alert).where(Alert.elder_id == user.id)
                      .order_by(Alert.id.desc()).limit(limit)).all()
    return rows