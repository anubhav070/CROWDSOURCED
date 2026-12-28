"""Firebase server credentials are never stored in the mobile application."""
import os
from pathlib import Path
import firebase_admin
from dotenv import load_dotenv
from firebase_admin import credentials, firestore

load_dotenv(Path(__file__).resolve().parents[1] / ".env")

def initialize():
    if not firebase_admin._apps:
        path = os.getenv("FIREBASE_SERVICE_ACCOUNT_PATH")
        if path:
            file = Path(path)
            if not file.is_absolute():
                file = Path(__file__).resolve().parents[1] / file
            firebase_admin.initialize_app(credentials.Certificate(str(file)))
        else:
            firebase_admin.initialize_app()

def get_firestore_client():
    initialize()
    return firestore.client()

