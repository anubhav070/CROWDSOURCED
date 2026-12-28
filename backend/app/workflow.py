"""Pure workflow rules shared by API endpoints and unit tests."""
import math

PENDING = "Pending"
ASSIGNED = "Assigned"
ON_SITE = "On Site"
REVIEW = "Pending Admin Verification"
REWORK = "Needs Rework"
RESOLVED = "Resolved"
REJECTED = "Rejected"
RADIUS_KM = 5.0
ARRIVAL_KM = 0.15
CATEGORIES = (
    "Road Issues", "Water Supply", "Electricity", "Sanitation", "Public Safety",
    "Healthcare", "Education", "Transport", "Parks & Recreation", "Other",
)
POINTS = {"citizen": 30, "officer": 45, "admin": 35}

def distance_km(lat1, lon1, lat2, lon2):
    a, b = map(math.radians, (lat1, lat2))
    dlat = b - a
    dlon = math.radians(lon2 - lon1)
    h = math.sin(dlat / 2)**2 + math.cos(a)*math.cos(b)*math.sin(dlon / 2)**2
    return 6371 * 2 * math.asin(math.sqrt(min(1, max(0, h))))

def is_nearby(report, lat, lon):
    return (report.get("status") == RESOLVED and report.get("published") is True
            and report.get("latitude") is not None and report.get("longitude") is not None
            and distance_km(lat, lon, report["latitude"], report["longitude"]) <= RADIUS_KM)

def is_on_site(report, lat, lon, accuracy):
    return (0 < accuracy <= 100 and report.get("latitude") is not None
            and report.get("longitude") is not None
            and distance_km(lat, lon, report["latitude"], report["longitude"]) <= ARRIVAL_KM)

def may_transition(role, uid, report, action):
    status = report.get("status")
    if role == "admin":
        return ((action == "assign" and status in (PENDING, ASSIGNED, REWORK)) or
                (action == "reject" and status == PENDING) or
                (action in ("approve", "rework") and status == REVIEW))
    if role == "officer" and report.get("assignedOfficerId") == uid:
        return ((action == "arrive" and status in (ASSIGNED, REWORK)) or
                (action == "submit" and status == ON_SITE))
    return False

def badge(role, points):
    levels = {"citizen": [(150, "City Hero"), (60, "Area Guardian"), (0, "Civic Starter")],
              "officer": [(200, "Field Champion"), (80, "Fast Responder"), (0, "Active Officer")],
              "admin": [(250, "People's Admin"), (100, "Model Ward"), (0, "Coordinator")]}
    return next(name for minimum, name in levels.get(role, levels["citizen"]) if points >= minimum)
