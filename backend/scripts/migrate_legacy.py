"""Dry-run by default. Review a backup of the Firebase data before --apply.
Run from backend: python -m scripts.migrate_legacy [--apply].
Old unresolved statuses without the new proof chain are reset to Pending.
"""
import argparse
from app.firebase_client import get_firestore_client
from firebase_admin import firestore
from app.workflow import PENDING, REVIEW, ASSIGNED, ON_SITE, REWORK, RESOLVED, REJECTED

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--apply",action="store_true")
    args=p.parse_args()
    db=get_firestore_client()
    print("Project:",db.project,"Mode:","APPLY" if args.apply else "DRY RUN")
    count=0
    for doc in db.collection("complaints").stream():
        d=doc.to_dict()
        if d.get("status") in (RESOLVED,REJECTED,PENDING):
            continue
        # New workflow docs have an explicit published flag. Do not touch those.
        if d.get("published") is False:
            continue
        print(doc.id,repr(d.get("status")),"-> Pending", "GPS available:",d.get("latitude") is not None and d.get("longitude") is not None)
        count+=1
        if args.apply:
            doc.reference.update({"legacyStatus":d.get("status"),"status":PENDING,"published":False,
                "assignedOfficerId":firestore.DELETE_FIELD,"assignedOfficerName":firestore.DELETE_FIELD,
                "arrivedAt":firestore.DELETE_FIELD,"proofSubmittedAt":firestore.DELETE_FIELD})
    print("Candidates:",count)

if __name__=="__main__": main()
