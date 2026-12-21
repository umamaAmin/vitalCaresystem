import secrets

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..deps import current_user
from ..models import Alert, CaregiverLink, ElderProfile, User, Vital
from ..schemas import LinkedElderOut, LinkJoinIn
from .vitals import _out

router = APIRouter(prefix="/link", tags=["link"])

_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # no 0/O/1/I confusion


def _new_code(db: Session) -> str:
    while True:
        code = "".join(secrets.choice(_ALPHABET) for _ in range(6))
        taken = db.scalar(select(ElderProfile).where(ElderProfile.link_code == code))
        if taken is None:
            return code


@router.get("/code")
def my_code(user: User = Depends(current_user), db: Session = Depends(get_db)):
    if user.role != "elderly":
        raise HTTPException(403, "Only elderly users have a link code")
    p = db.get(ElderProfile, user.id)
    if p is None:
        p = ElderProfile(user_id=user.id)
        db.add(p)
    if not p.link_code:
        p.link_code = _new_code(db)
    db.commit()
    return {"code": p.link_code}


@router.post("/join")
def join(data: LinkJoinIn, user: User = Depends(current_user),
         db: Session = Depends(get_db)):
    if user.role != "caregiver":
        raise HTTPException(403, "Only caregivers can link an elder")
    p = db.scalar(select(ElderProfile).where(
        ElderProfile.link_code == data.code.strip().upper()))
    if p is None:
        raise HTTPException(404, "Code not found. Check and try again")
    exists = db.scalar(select(CaregiverLink).where(
        CaregiverLink.elder_id == p.user_id,
        CaregiverLink.caregiver_id == user.id))
    if exists is None:
        db.add(CaregiverLink(elder_id=p.user_id, caregiver_id=user.id))
        db.commit()
    elder = db.get(User, p.user_id)
    return {"message": f"Linked with {elder.full_name}"}


@router.get("/elders", response_model=list[LinkedElderOut])
def my_elders(user: User = Depends(current_user), db: Session = Depends(get_db)):
    if user.role != "caregiver":
        raise HTTPException(403, "Only caregivers have linked elders")
    links = db.scalars(select(CaregiverLink).where(
        CaregiverLink.caregiver_id == user.id,
        CaregiverLink.status == "active")).all()
    result = []
    for link in links:
        elder = db.get(User, link.elder_id)
        v = db.scalar(select(Vital).where(Vital.user_id == elder.id)
                      .order_by(Vital.id.desc()).limit(1))
        alerts = db.scalars(select(Alert).where(Alert.elder_id == elder.id)
                            .order_by(Alert.id.desc()).limit(5)).all()
        result.append(LinkedElderOut(
            id=elder.id, full_name=elder.full_name,
            latest=_out(v) if v else None,
            recent_alerts=alerts))
    return result