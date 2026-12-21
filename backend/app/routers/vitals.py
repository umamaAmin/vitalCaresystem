from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..deps import current_user
from ..models import Alert, User, Vital
from ..schemas import VitalIn, VitalOut
from ..security import DEV_MODE

router = APIRouter(prefix="/vitals", tags=["vitals"])


def _status(v: Vital) -> str:
    # Simple fixed thresholds. Baseline (median/MAD) engine comes later.
    if v.spo2 < 90 or v.heart_rate < 40 or v.heart_rate > 140 or v.temperature >= 39.5:
        return "critical"
    if (v.spo2 < 94 or v.heart_rate < 50 or v.heart_rate > 110
            or v.temperature >= 38 or v.temperature < 35.5):
        return "warning"
    return "normal"


def _out(v: Vital) -> VitalOut:
    return VitalOut(id=v.id, heart_rate=v.heart_rate, spo2=v.spo2,
                    temperature=v.temperature, created_at=v.created_at,
                    status=_status(v))


def _elder_only(user: User) -> None:
    if user.role != "elderly":
        raise HTTPException(403, "Only elderly users have vitals")


@router.post("", response_model=VitalOut, status_code=201)
def add_vital(data: VitalIn, user: User = Depends(current_user),
              db: Session = Depends(get_db)):
    _elder_only(user)
    v = Vital(user_id=user.id, **data.model_dump())
    db.add(v)
    db.commit()
    db.refresh(v)

    status = _status(v)
    if status != "normal":
        db.add(Alert(
            elder_id=user.id, type="vital", severity=status, vital_id=v.id,
            message=f"HR {v.heart_rate} bpm, SpO2 {v.spo2}%, Temp {v.temperature} C",
        ))
        db.commit()
    return _out(v)


@router.get("/latest", response_model=VitalOut)
def latest(user: User = Depends(current_user), db: Session = Depends(get_db)):
    _elder_only(user)
    v = db.scalar(select(Vital).where(Vital.user_id == user.id)
                  .order_by(Vital.id.desc()).limit(1))
    if v is None:
        raise HTTPException(404, "No vitals yet")
    return _out(v)


@router.get("/history", response_model=list[VitalOut])
def history(limit: int = Query(30, ge=1, le=200),
            user: User = Depends(current_user),
            db: Session = Depends(get_db)):
    _elder_only(user)
    rows = db.scalars(select(Vital).where(Vital.user_id == user.id)
                      .order_by(Vital.id.desc()).limit(limit)).all()
    return [_out(v) for v in rows]

@router.get("/dev/elders")
def dev_list_elders(db: Session = Depends(get_db)):
    """DEV ONLY: ids of all verified elderly users, for the simulator."""
    if not DEV_MODE:
        raise HTTPException(404, "Not found")
    rows = db.scalars(select(User).where(
        User.role == "elderly", User.is_verified == True)).all()  # noqa: E712
    return [{"id": u.id, "name": u.full_name} for u in rows]


@router.post("/dev/{user_id}", response_model=VitalOut, status_code=201)
def dev_add_vital(user_id: int, data: VitalIn,
                  db: Session = Depends(get_db)):
    """DEV ONLY: simulator posts a reading for any elderly user id."""
    if not DEV_MODE:
        raise HTTPException(404, "Not found")
    user = db.get(User, user_id)
    if user is None or user.role != "elderly":
        raise HTTPException(404, "Elderly user not found")
    v = Vital(user_id=user.id, **data.model_dump())
    db.add(v)
    db.commit()
    db.refresh(v)
    status = _status(v)
    if status != "normal":
        db.add(Alert(
            elder_id=user.id, type="vital", severity=status, vital_id=v.id,
            message=f"HR {v.heart_rate} bpm, SpO2 {v.spo2}%, Temp {v.temperature} C",
        ))
        db.commit()
    return _out(v)