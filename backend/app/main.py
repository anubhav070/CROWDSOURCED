import math
from pathlib import Path

import joblib
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

app = FastAPI(title="Civic Issue AI & Geo Backend", version="2.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

MODEL_PATH = Path(__file__).parent / "ml" / "classifier.joblib"
_model = None

DEPARTMENT_MAP = {
    "Roads": "Public Works & Roads Dept",
    "Waste Management": "Solid Waste Management Dept",
    "Water Supply": "Water Supply Board",
    "Electrical": "Streetlight & Electrical Dept",
    "Drainage": "Drainage & Sanitation Dept",
    "General": "Municipal Helpdesk",
}

HIGH_PRIORITY_KEYWORDS = {
    "accident", "open manhole", "sparking", "hanging wire", "electric",
    "flooding", "contaminated", "emergency", "dangerous", "huge", "broken",
    "school", "hospital", "fire", "injury", "collapse",
}

LOW_PRIORITY_KEYWORDS = {
    "minor", "small", "suggestion", "painting", "faded", "cosmetic",
}


def load_model():
    global _model
    if _model is None and MODEL_PATH.exists():
        _model = joblib.load(MODEL_PATH)
    return _model


def rule_based_category(text: str) -> str:
    t = text.lower()
    if any(k in t for k in ["pothole", "road", "footpath", "speed breaker", "highway"]):
        return "Roads"
    if any(k in t for k in ["garbage", "trash", "dustbin", "waste", "smell"]):
        return "Waste Management"
    if any(k in t for k in ["water", "pipeline", "tap", "leak"]):
        return "Water Supply"
    if any(k in t for k in ["light", "electric", "pole", "wire", "transformer", "power"]):
        return "Electrical"
    if any(k in t for k in ["drain", "sewage", "manhole", "gutter", "logging"]):
        return "Drainage"
    return "General"


def calculate_priority(text: str):
    t = text.lower()
    if any(k in t for k in HIGH_PRIORITY_KEYWORDS):
        return "High", 5
    if any(k in t for k in LOW_PRIORITY_KEYWORDS):
        return "Low", 2
    return "Medium", 3


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371.0
    d_lat = math.radians(lat2 - lat1)
    d_lon = math.radians(lon2 - lon1)
    a = (
        math.sin(d_lat / 2) ** 2
        + math.cos(math.radians(lat1))
        * math.cos(math.radians(lat2))
        * math.sin(d_lon / 2) ** 2
    )
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


class ClassifyRequest(BaseModel):
    description: str


class ClassifyResponse(BaseModel):
    category: str
    department: str
    priority: str
    priority_score: int
    confidence: float


class DistanceRequest(BaseModel):
    lat1: float
    lon1: float
    lat2: float
    lon2: float


@app.get("/")
def health_check():
    return {
        "status": "ok",
        "model_loaded": load_model() is not None,
    }


@app.post("/ai/classify", response_model=ClassifyResponse)
def classify_complaint(req: ClassifyRequest):
    text = req.description.strip()
    model = load_model()

    if model is not None and text:
        category = str(model.predict([text])[0])
        confidence = (
            round(float(max(model.predict_proba([text])[0])), 2)
            if hasattr(model, "predict_proba")
            else 0.75
        )
    else:
        category = rule_based_category(text)
        confidence = 0.65

    priority, score = calculate_priority(text)
    department = DEPARTMENT_MAP.get(category, "Municipal Helpdesk")

    return ClassifyResponse(
        category=category,
        department=department,
        priority=priority,
        priority_score=score,
        confidence=confidence,
    )


@app.post("/geo/distance")
def check_distance(req: DistanceRequest):
    dist_km = haversine_km(req.lat1, req.lon1, req.lat2, req.lon2)
    return {
        "distance_km": round(dist_km, 4),
        "is_duplicate_50m": dist_km <= 0.05,
        "within_5km": dist_km <= 5.0,
    }

# Secure civic workflow endpoints; AI and geo APIs above remain available.
from .civic_api import router as civic_router
app.include_router(civic_router)
