from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .database import Base, engine
from . import models  # noqa: F401  (makes sure all tables are registered)
from .routers import auth, profile, vitals, alerts, link

Base.metadata.create_all(bind=engine)

app = FastAPI(title="Health Mate API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(profile.router)
app.include_router(vitals.router)
app.include_router(alerts.router)
app.include_router(link.router)


@app.get("/")
def health():
    return {"status": "ok", "app": "Health Mate API"}