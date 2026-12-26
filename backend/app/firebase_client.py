import os
from pathlib import Path

import firebase_admin
from dotenv import load_dotenv
from firebase_admin import credentials, firestore

load_dotenv()

_db = None


def get_firestore_client():
    """Initialize Firebase Admin SDK once and return the Firestore client."""
    global _db
    if _db is not None:
        return _db

    cred_path = os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH", "serviceAccountKey.json")
    resolved_path = Path(__file__).resolve().parent.parent / cred_path

    if not resolved_path.exists():
        print(f"[WARNING] Firebase key not found at: {resolved_path}")
        print("[WARNING] Backend will run without Firestore Admin access.")
        return None

    if not firebase_admin._apps:
        cred = credentials.Certificate(str(resolved_path))
        firebase_admin.initialize_app(cred)

    _db = firestore.client()
    return _db
