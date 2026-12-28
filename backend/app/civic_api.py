"""Authenticated workflow API. Clients cannot write workflow or points directly."""
import base64
import hashlib
import binascii
import io
import logging
import time
from typing import Literal, Optional
from fastapi import APIRouter, Depends, HTTPException, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from firebase_admin import auth, firestore
from google.cloud.firestore_v1.base_query import FieldFilter
from PIL import Image, ImageOps, UnidentifiedImageError
from pydantic import BaseModel, Field
from .firebase_client import get_firestore_client
from . import cloudinary_media as media
from . import advanced_ai as ai
from .workflow import *

router = APIRouter(prefix="/civic")
bearer = HTTPBearer(auto_error=False)
log = logging.getLogger(__name__)
MAX_IMAGE = 3 * 1024 * 1024
Image.MAX_IMAGE_PIXELS = 20_000_000

def fail(status, detail):
    raise HTTPException(status, detail)

def now():
    return int(time.time() * 1000)

def db():
    try:
        return get_firestore_client()
    except Exception:
        log.exception("Firebase unavailable")
        fail(503, "Firebase server is not configured. Check backend credentials.")

def current_user(credentials: HTTPAuthorizationCredentials = Depends(bearer)):
    if not credentials:
        fail(401, "Please sign in.")
    database = db()
    try:
        token = auth.verify_id_token(credentials.credentials, check_revoked=True)
    except Exception:
        fail(401, "Session expired or invalid. Sign in again.")
    snap = database.collection("users").document(token["uid"]).get()
    if not snap.exists:
        fail(403, "Account profile not found. Sign in again.")
    user = snap.to_dict()
    if user.get("isActive") is False or user.get("role") not in ("citizen", "admin", "officer"):
        fail(403, "Account is inactive or has no valid role.")
    return {"uid": token["uid"], **{k: v for k, v in user.items() if k != "uid"}}

def require(user, role):
    if user["role"] != role:
        fail(403, "This action is not available for your role.")

class Coordinates(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)

class GPS(Coordinates):
    accuracy: float = Field(gt=0, le=1000)

class Report(GPS):
    title: str = Field(min_length=3, max_length=100)
    description: str = Field(min_length=5, max_length=2000)
    category: str
    location: str = Field(default="", max_length=300)
    photo: Optional[str] = Field(default=None, max_length=MAX_IMAGE * 2)
    requestId: Optional[str] = Field(default=None, min_length=8, max_length=100, pattern=r"^[A-Za-z0-9_-]+$")
    language: Literal["en","hi","mr"] = "en"

class Officer(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    email: str = Field(min_length=5, max_length=200)
    password: str = Field(min_length=8, max_length=128)
    department: str
    area: str = Field(min_length=2, max_length=100)
    phone: str = Field(default="", max_length=20)

class Assign(BaseModel):
    officerId: str = Field(min_length=1, max_length=128)

class Proof(GPS):
    capture: GPS
    photo: str = Field(min_length=1, max_length=MAX_IMAGE * 2)
    remarks: str = Field(min_length=5, max_length=1000)

class Review(BaseModel):
    confirmed: Literal[True]
    title: str = Field(min_length=3, max_length=100)
    summary: str = Field(min_length=5, max_length=1000)

class Reason(BaseModel):
    reason: str = Field(min_length=5, max_length=1000)

class AnalyzeIssue(BaseModel):
    text: str = Field(min_length=5, max_length=2000)
    language: Literal["en","hi","mr"] = "en"
    photo: Optional[str] = Field(default=None, max_length=MAX_IMAGE * 2)

class Feedback(BaseModel):
    rating: int = Field(ge=1,le=5)
    comment: str = Field(default="",max_length=500)

class FeedLocation(BaseModel):
    mode: Literal["live", "home"]
    latitude: Optional[float] = Field(default=None, ge=-90, le=90)
    longitude: Optional[float] = Field(default=None, ge=-180, le=180)

def clean(text, minimum=1):
    text = text.strip()
    if len(text) < minimum:
        fail(422, "Please enter valid text.")
    return text

def encode_photo(photo):
    try:
        data = base64.b64decode(photo, validate=True)
        if not data or len(data) > MAX_IMAGE:
            fail(413, "Photo must be under 3 MB.")
        with Image.open(io.BytesIO(data)) as opened:
            if opened.format not in ("JPEG", "PNG", "WEBP"):
                fail(422, "Unsupported image type.")
            image = ImageOps.exif_transpose(opened).convert("RGB")
            image.thumbnail((1280, 1280))
            out = io.BytesIO()
            image.save(out, format="JPEG", quality=82)
            return out.getvalue()
    except (binascii.Error, UnidentifiedImageError, OSError, ValueError, Image.DecompressionBombError):
        fail(422, "Invalid photo. Capture a new image.")

def save_photo(complaint_id, kind, data):
    try:
        return media.upload_photo(complaint_id, kind, data)
    except media.MediaError as exc:
        fail(503, str(exc))

def cleanup_photo(path):
    if path:
        try:
            media.delete_photo(path)
        except media.MediaError:
            log.warning("Could not remove orphan image %s", path)

def photo_response(ref, complaint_id, kind):
    if not media.matches(ref, complaint_id, kind):
        fail(404, "Photo unavailable or not migrated to Cloudinary.")
    try:
        data = media.download_photo(ref)
    except media.MediaError as exc:
        fail(503, str(exc))
    return Response(content=data, media_type="image/jpeg", headers={"Cache-Control": "private, no-store"})

def load_report(ref, transaction=None):
    snap = ref.get(transaction=transaction)
    if not snap.exists:
        fail(404, "Complaint not found.")
    return snap.to_dict()

def check_transition(user, report, action):
    if not may_transition(user["role"], user["uid"], report, action):
        fail(409, "This action is not allowed for the current complaint status or account.")

def get_ref(database, complaint_id):
    if "/" in complaint_id:
        fail(400, "Invalid complaint ID.")
    return database.collection("complaints").document(complaint_id)

def notification(transaction, database, uid, complaint_id, title, message, suffix):
    if uid:
        ref = database.collection("users").document(uid).collection("notifications").document(f"{complaint_id}-{suffix}")
        transaction.set(ref, {"complaintId": complaint_id, "title": title, "message": message,
                              "createdAt": now(), "read": False})

@router.post("/complaints")
def create_report(req: Report, user=Depends(current_user)):
    require(user, "citizen")
    if req.category not in CATEGORIES:
        fail(422, "Select a valid category.")
    if req.accuracy > 100:
        fail(422, "GPS accuracy is low. Capture location again outdoors.")
    title, description = clean(req.title, 3), clean(req.description, 5)
    database = db()
    # Stable per-user request ID makes retry after network timeout safe.
    ref = (database.collection("complaints").document(hashlib.sha256((user["uid"]+":"+req.requestId).encode()).hexdigest()[:40])
           if req.requestId else database.collection("complaints").document())
    if req.requestId and ref.get().exists:
        return {"id":ref.id,"reused":True}
    jpeg = encode_photo(req.photo) if req.photo else None
    prediction = ai.analyze(title+" "+description,req.language,jpeg)
    quality = prediction["photoQuality"] or {}
    # Scan matching categories only, not the entire city on each submit.
    candidates = {}
    for category in {req.category,prediction["category"]}:
        for scan in database.collection("complaints").where(filter=FieldFilter("category","==",category)).stream():
            if scan.id != ref.id: candidates[scan.id]=scan.to_dict()
    duplicate = ai.duplicate_candidate({"title":title,"description":description,"latitude":req.latitude,"longitude":req.longitude,
                                  "category":req.category,"hash":quality.get("hash")},candidates.items())
    image = save_photo(ref.id,"before",jpeg) if jpeg else None
    ts=now()
    data = {"title":title,"description":description,"category":req.category,"aiCategory":prediction["category"],
            "department":prediction["department"],"priority":prediction["priority"],"priorityScore":prediction["priorityScore"],
            "aiMethod":prediction["method"],"aiConfidence":prediction["confidence"],"vision":prediction["vision"],
            "photoWarnings":quality.get("warnings",[]),"beforeHash":quality.get("hash"),"language":req.language,
            "slaHours":prediction["slaHours"],"dueAt":ts+prediction["slaHours"]*3600000,
            "location":req.location.strip(),"latitude":req.latitude,"longitude":req.longitude,"locationAccuracy":req.accuracy,
            "userId":user["uid"],"userName":user.get("name","Citizen"),"isAnonymous":False,"imagePath":image,
            "status":PENDING,"published":False,"appreciationCount":0,"possibleDuplicateId":duplicate["id"] if duplicate else None,
            "duplicateDetails":duplicate,"createdAt":ts,"updatedAt":ts,"requestId":req.requestId}
    try:
        ref.create(data)
    except Exception:
        if req.requestId:
            # If a concurrent retry created the document, retain its own photo and clean ours.
            try: existing=ref.get()
            except Exception: raise
            if existing.exists:
                if existing.to_dict().get("imagePath")!=image:cleanup_photo(image)
                return {"id":ref.id,"reused":True}
        cleanup_photo(image)
        raise
    return {"id":ref.id,"reused":False}

@router.post("/ai/analyze")
def ai_analyze(req: AnalyzeIssue,user=Depends(current_user)):
    require(user,"citizen")
    result=ai.analyze(clean(req.text,5),req.language,encode_photo(req.photo) if req.photo else None)
    # Preview never writes complaint or uploads to Cloudinary. No photo hashes exposed here.
    if result["photoQuality"]: result["photoQuality"].pop("hash",None)
    result["guidance"]={
        "en":"Check the title, selected category and issue details. Add the location and a clear photo before submitting.",
        "hi":"शीर्षक और श्रेणी जाँचें। शिकायत भेजने से पहले स्थान और स्पष्ट फोटो जोड़ें।",
        "mr":"शीर्षक आणि श्रेणी तपासा. तक्रार पाठवण्यापूर्वी ठिकाण आणि स्पष्ट फोटो जोडा."
    }[req.language]
    return result

@router.get("/complaints/{complaint_id}/recommendations")
def recommendations(complaint_id:str,user=Depends(current_user)):
    require(user,"admin")
    database=db(); report=load_report(get_ref(database,complaint_id))
    officers=[(s.id,s.to_dict()) for s in database.collection("users").where(filter=FieldFilter("role","==","officer")).stream()]
    reports=[s.to_dict() for s in database.collection("complaints").stream()]
    return ai.officer_recommendations(report,officers,reports)

@router.get("/admin/analytics")
def admin_analytics(user=Depends(current_user)):
    require(user,"admin")
    return ai.analytics([(s.id,s.to_dict()) for s in db().collection("complaints").stream()],now())

@router.post("/complaints/{complaint_id}/feedback")
def feedback(complaint_id:str,req:Feedback,user=Depends(current_user)):
    require(user,"citizen")
    database=db();ref=get_ref(database,complaint_id)
    @firestore.transactional
    def mutate(tx):
        report=load_report(ref,tx)
        if report.get("userId")!=user["uid"] or report.get("status")!=RESOLVED:
            fail(404,"A resolved complaint of your own is required.")
        tx.update(ref,{"rating":req.rating,"feedback":req.comment.strip(),"feedbackAt":now()})
    mutate(database.transaction())
    return {"ok":True}

@router.post("/complaints/{complaint_id}/reopen")
def reopen(complaint_id:str,req:Reason,user=Depends(current_user)):
    require(user,"citizen")
    reason=clean(req.reason,5)
    database=db();ref=get_ref(database,complaint_id)
    @firestore.transactional
    def mutate(tx):
        report=load_report(ref,tx)
        if report.get("userId")!=user["uid"] or report.get("status")!=RESOLVED:
            fail(404,"A resolved complaint of your own is required.")
        if report.get("reopenCount",0)>=1:
            fail(409,"You have already reopened this report once. Contact the civic team.")
        if not report.get("assignedOfficerId") or report.get("latitude") is None or report.get("longitude") is None:
            fail(409,"This legacy report needs manual administrator review.")
        ts=now()
        # Hide community post until a fresh on-site proof is approved. Never award twice.
        tx.update(ref,{"status":REWORK,"published":False,"reopenCount":1,"reopenReason":reason,
                       "reopenedAt":ts,"reviewReason":reason,"rating":None,"feedback":None,
                       "dueAt":ts+ai.SLA_HOURS.get(report.get("priority"),72)*3600000,
                       "pointsAwardedAt":report.get("pointsAwardedAt") or report.get("resolvedAt") or ts,
                       "arrivedAt":None,"proofSubmittedAt":None,"updatedAt":ts})
        notification(tx,database,report.get("assignedOfficerId"),ref.id,"Complaint reopened","Citizen requested further work. Fresh site verification is required.","reopened")
    mutate(database.transaction())
    return {"ok":True}

@router.post("/complaints/{complaint_id}/escalate")
def escalate(complaint_id:str,req:Reason,user=Depends(current_user)):
    require(user,"admin")
    reason=clean(req.reason,5);database=db();ref=get_ref(database,complaint_id)
    @firestore.transactional
    def mutate(tx):
        report=load_report(ref,tx)
        if report.get("status") in (RESOLVED,REJECTED):fail(409,"Only open complaints can be escalated.")
        ts=now();old_due=ai.due_at(report)
        new_due=min(old_due,ts+4*3600000) if old_due else ts+4*3600000
        tx.update(ref,{"priority":"Critical","priorityScore":5,"dueAt":new_due,"escalatedAt":ts,
                       "escalationReason":reason,"updatedAt":ts})
        notification(tx,database,report.get("assignedOfficerId"),ref.id,"Priority escalated","Administrator escalated your assigned task.","escalation")
    mutate(database.transaction())
    return {"ok":True}

@router.get("/complaints/{complaint_id}/photo/{kind}")
def complaint_photo(complaint_id: str, kind: Literal["before", "after"], user=Depends(current_user)):
    report = load_report(get_ref(db(), complaint_id))
    role, uid = user["role"], user["uid"]
    allowed = (role == "admin" or
               (role == "officer" and report.get("assignedOfficerId") == uid) or
               (role == "citizen" and report.get("userId") == uid and
                (kind == "before" or report.get("status") == RESOLVED)))
    if not allowed:
        fail(404, "Photo unavailable.")
    field = "imagePath" if kind == "before" else "afterPhotoPath"
    return photo_response(report.get(field), complaint_id, kind)

@router.post("/officers")
def create_officer(req: Officer, user=Depends(current_user)):
    require(user, "admin")
    if req.department not in CATEGORIES:
        fail(422, "Select a valid department.")
    name, area = clean(req.name, 2), clean(req.area, 2)
    database = db()
    try:
        account = auth.create_user(email=req.email.strip().lower(), password=req.password, display_name=name)
    except auth.EmailAlreadyExistsError:
        fail(409, "This email is already registered.")
    except ValueError:
        fail(422, "Check the email and password.")
    try:
        database.collection("users").document(account.uid).create({
            "name": name, "email": account.email, "role": "officer", "department": req.department,
            "area": area, "phone": req.phone.strip(), "isActive": True, "points": 0,
            "resolved_count": 0, "appreciations": 0, "createdAt": now(), "createdByAdmin": user["uid"]})
    except Exception:
        auth.delete_user(account.uid)
        raise
    return {"id": account.uid}

@router.post("/complaints/{complaint_id}/assign")
def assign(complaint_id: str, req: Assign, user=Depends(current_user)):
    require(user, "admin")
    database = db()
    ref = get_ref(database, complaint_id)
    if "/" in req.officerId:
        fail(422, "Invalid officer.")
    officer_ref = database.collection("users").document(req.officerId)
    @firestore.transactional
    def mutate(tx):
        report = load_report(ref, tx)
        check_transition(user, report, "assign")
        officer = officer_ref.get(transaction=tx).to_dict() or {}
        if officer.get("role") != "officer" or officer.get("isActive") is False:
            fail(422, "Choose an active officer.")
        tx.update(ref, {"assignedOfficerId": req.officerId, "assignedOfficerName": officer.get("name", "Officer"),
                        "status": ASSIGNED, "assignedAt": now(), "arrivedAt":None,"proofSubmittedAt":None,"updatedAt": now()})
        notification(tx, database, report.get("userId"), ref.id, "Officer assigned",
                     "An officer has been assigned to your complaint.", "assigned")
        notification(tx, database, req.officerId, ref.id, "New task", report["title"], "task")
    mutate(database.transaction())
    return {"ok": True}

@router.post("/complaints/{complaint_id}/arrive")
def arrive(complaint_id: str, req: GPS, user=Depends(current_user)):
    require(user, "officer")
    database = db()
    ref = get_ref(database, complaint_id)
    @firestore.transactional
    def mutate(tx):
        report = load_report(ref, tx)
        check_transition(user, report, "arrive")
        if not is_on_site(report, req.latitude, req.longitude, req.accuracy):
            fail(422, "Move within 150 metres of the complaint and capture accurate GPS.")
        tx.update(ref, {"status": ON_SITE, "arrivedAt": now(), "arrivalLatitude": req.latitude,
                        "arrivalLongitude": req.longitude, "arrivalAccuracy": req.accuracy, "updatedAt": now()})
    mutate(database.transaction())
    return {"ok": True}

@router.post("/complaints/{complaint_id}/submit")
def submit(complaint_id: str, req: Proof, user=Depends(current_user)):
    require(user, "officer")
    database = db()
    ref = get_ref(database, complaint_id)
    report = load_report(ref)
    check_transition(user, report, "submit")
    remarks = clean(req.remarks, 5)
    if not is_on_site(report, req.latitude, req.longitude, req.accuracy) or not is_on_site(report, req.capture.latitude, req.capture.longitude, req.capture.accuracy):
        fail(422, "Capture and submit the after-photo at the complaint location.")
    jpeg=encode_photo(req.photo)
    quality=ai.photo_features(jpeg)
    hash_diff=ai.hash_distance(report.get("beforeHash"),quality["hash"])
    path = save_photo(ref.id, "after", jpeg)
    @firestore.transactional
    def mutate(tx):
        latest = load_report(ref, tx)
        check_transition(user, latest, "submit")
        if not is_on_site(latest, req.latitude, req.longitude, req.accuracy):
            fail(422, "Proof must be submitted from the complaint location.")
        tx.update(ref, {"status": REVIEW, "afterPhotoPath": path, "officerRemarks": remarks,
                        "afterHash":quality["hash"],"proofWarnings":quality["warnings"],"proofHashDistance":hash_diff,
                        "proofLatitude": req.latitude, "proofLongitude": req.longitude,
                        "proofAccuracy": req.accuracy, "captureLatitude": req.capture.latitude, "captureLongitude": req.capture.longitude, "captureAccuracy": req.capture.accuracy, "proofSubmittedAt": now(), "updatedAt": now()})
    try:
        mutate(database.transaction())
    except Exception:
        cleanup_photo(path)
        raise
    return {"ok": True}

@router.post("/complaints/{complaint_id}/approve")
def approve(complaint_id: str, req: Review, user=Depends(current_user)):
    require(user, "admin")
    title, summary = clean(req.title, 3), clean(req.summary, 5)
    database = db()
    ref = get_ref(database, complaint_id)
    @firestore.transactional
    def mutate(tx):
        report = load_report(ref, tx)
        check_transition(user, report, "approve")
        if not media.matches(report.get("afterPhotoPath"), ref.id, "after") or not report.get("arrivedAt") or not report.get("proofSubmittedAt"):
            fail(422, "New on-site photo proof is required before approval.")
        award=not report.get("pointsAwardedAt")
        participants = [(report.get("userId"), "citizen"), (report.get("assignedOfficerId"), "officer"), (user["uid"], "admin")] if award else []
        profiles = []
        for uid, role in participants:
            if uid:
                p = database.collection("users").document(uid)
                snap = p.get(transaction=tx)
                if snap.exists and snap.to_dict().get("role") == role:
                    profiles.append((p, role))
        tx.update(ref, {"status": RESOLVED, "resolvedAt": now(), "updatedAt": now(), "published": True,
                        "approvedBy": user["uid"], "publicTitle": title, "publicSummary": summary,
                        "pointsAwardedAt":report.get("pointsAwardedAt") or now()})
        for p, role in profiles:
            tx.update(p, {"points": firestore.Increment(POINTS[role]), "resolved_count": firestore.Increment(1)})
        notification(tx, database, report.get("userId"), ref.id, "Complaint resolved",
                     "Admin verified the officer's work. Open your complaint to see the proof.", "resolved")
        notification(tx, database, report.get("assignedOfficerId"), ref.id, "Proof approved",
                     "Your work is verified. Appreciation points have been awarded." if award else "Your rework has been verified.", "resolved")
    mutate(database.transaction())
    return {"ok": True}

@router.post("/complaints/{complaint_id}/{action}")
def send_back(complaint_id: str, action: Literal["rework", "reject"], req: Reason, user=Depends(current_user)):
    require(user, "admin")
    reason = clean(req.reason, 5)
    database = db()
    ref = get_ref(database, complaint_id)
    @firestore.transactional
    def mutate(tx):
        report = load_report(ref, tx)
        check_transition(user, report, action)
        tx.update(ref, {"status": REWORK if action == "rework" else REJECTED,
                        "reviewReason": reason, "updatedAt": now()})
        uid = report.get("assignedOfficerId") if action == "rework" else report.get("userId")
        notification(tx, database, uid, ref.id, "Rework required" if action == "rework" else "Complaint rejected",
                     reason, f"{action}-{now()}")
    mutate(database.transaction())
    return {"ok": True}

@router.put("/home")
def set_home(req: Coordinates, user=Depends(current_user)):
    require(user, "citizen")
    db().collection("users").document(user["uid"]).update({"homeLat": req.latitude, "homeLng": req.longitude})
    return {"ok": True}

@router.delete("/home")
def clear_home(user=Depends(current_user)):
    require(user, "citizen")
    db().collection("users").document(user["uid"]).update({"homeLat": firestore.DELETE_FIELD, "homeLng": firestore.DELETE_FIELD})
    return {"ok": True}

def feed_center(req, user):
    if req.mode == "home":
        if user.get("homeLat") is None or user.get("homeLng") is None:
            fail(422, "Set your home location first.")
        return user["homeLat"], user["homeLng"]
    if req.latitude is None or req.longitude is None:
        fail(422, "Enable location or choose saved home.")
    return req.latitude, req.longitude

@router.post("/community")
def community(req: FeedLocation, user=Depends(current_user)):
    lat, lon = feed_center(req, user)
    items = []
    # Private complaints never leave this trusted server. Public DTO contains no reporter ID, email, or exact location.
    for snap in db().collection("complaints").where(filter=FieldFilter("status", "==", RESOLVED)).stream():
        d = snap.to_dict()
        if is_nearby(d, lat, lon):
            items.append({"id": snap.id, "title": d.get("publicTitle", "Civic issue resolved"),
                          "summary": d.get("publicSummary", ""), "category": d.get("category", "Other"),
                          "resolvedAt": d.get("resolvedAt", 0), "distanceKm": round(distance_km(lat, lon, d["latitude"], d["longitude"]), 1),
                          "hasPhoto": media.matches(d.get("afterPhotoPath"), snap.id, "after"), "appreciationCount": d.get("appreciationCount", 0),
                          "officerName": d.get("assignedOfficerName", "Field officer")})
    items.sort(key=lambda x: x["resolvedAt"], reverse=True)
    return items[:100]

@router.post("/community/{complaint_id}/photo")
def community_photo(complaint_id: str, req: FeedLocation, user=Depends(current_user)):
    lat, lon = feed_center(req, user)
    report = load_report(get_ref(db(), complaint_id))
    if not is_nearby(report, lat, lon) or not report.get("afterPhotoPath"):
        fail(404, "Photo unavailable.")
    return photo_response(report["afterPhotoPath"], complaint_id, "after")

@router.post("/community/{complaint_id}/appreciate")
def appreciate(complaint_id: str, req: FeedLocation, user=Depends(current_user)):
    require(user, "citizen")
    lat, lon = feed_center(req, user)
    database = db()
    ref = get_ref(database, complaint_id)
    like_ref = ref.collection("appreciations").document(user["uid"])
    @firestore.transactional
    def mutate(tx):
        report = load_report(ref, tx)
        if not is_nearby(report, lat, lon):
            fail(404, "No nearby resolved complaint found.")
        if report.get("userId") == user["uid"]:
            fail(422, "You cannot appreciate your own report.")
        if like_ref.get(transaction=tx).exists:
            return False
        profiles = []
        for uid, points in [(report.get("userId"), 2), (report.get("assignedOfficerId"), 3)]:
            if uid:
                p = database.collection("users").document(uid)
                if p.get(transaction=tx).exists:
                    profiles.append((p, points))
        tx.create(like_ref, {"fromUserId": user["uid"], "createdAt": now()})
        tx.update(ref, {"appreciationCount": firestore.Increment(1)})
        for p, points in profiles:
            tx.update(p, {"points": firestore.Increment(points), "appreciations": firestore.Increment(1)})
        return True
    return {"added": mutate(database.transaction())}

@router.get("/leaderboard/{role}")
def leaderboard(role: Literal["citizen", "officer", "admin"], user=Depends(current_user)):
    entries = []
    for snap in db().collection("users").where(filter=FieldFilter("role", "==", role)).stream():
        d = snap.to_dict()
        points = max(0, int(d.get("points", 0)))
        if d.get("isActive") is False or points == 0:
            continue
        entries.append({"name": d.get("name", "Contributor"), "points": points, "role": role,
                        "badge": badge(role, points), "resolvedCount": d.get("resolved_count", 0),
                        "appreciations": d.get("appreciations", 0), "isMe": snap.id == user["uid"]})
    entries.sort(key=lambda d: (-d["points"], d["name"].lower()))
    return entries[:100]
