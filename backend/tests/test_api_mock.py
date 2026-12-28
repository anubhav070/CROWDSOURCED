"""Endpoint tests with an in-memory Firestore double. No Firebase credentials or real writes."""
import base64
import io
import sys
import types
import unittest
from unittest.mock import patch
from PIL import Image
from fastapi import HTTPException

# Unit tests can run even in a sandbox without the Firebase SDK.
try:
    import firebase_admin
except ImportError:
    fake = types.ModuleType("firebase_admin")
    fake.auth = types.SimpleNamespace(EmailAlreadyExistsError=type("EmailAlreadyExistsError",(Exception,),{}))
    fake.firestore = types.SimpleNamespace(transactional=lambda f:f, Increment=lambda n: n, DELETE_FIELD=object())
    fake.credentials = types.SimpleNamespace()
    fake.storage = types.SimpleNamespace()
    sys.modules["firebase_admin"] = fake
    for module in ("google","google.cloud","google.cloud.firestore_v1"):
        sys.modules.setdefault(module,types.ModuleType(module))
    field = types.ModuleType("google.cloud.firestore_v1.base_query")
    field.FieldFilter = lambda name,op,value: (name,op,value)
    sys.modules[field.__name__] = field
from app import civic_api as api
from app.workflow import *

class Increment:
    def __init__(self,n): self.n=n

class Snap:
    def __init__(self,ref): self.reference=ref;self.id=ref.id
    @property
    def exists(self): return self.reference.path in self.reference.db.rows
    def to_dict(self): return dict(self.reference.db.rows[self.reference.path]) if self.exists else None

class Ref:
    def __init__(self,db,path): self.db=db;self.path=path;self.id=path.rsplit("/",1)[-1]
    def collection(self,name): return Collection(self.db,self.path+"/"+name)
    def get(self,transaction=None):
        if transaction and transaction.wrote: raise AssertionError("Read after write in transaction")
        return Snap(self)
    def create(self,data):
        if self.path in self.db.rows: raise AssertionError("Already exists")
        self.set(data)
    def set(self,data): self.db.rows[self.path]=dict(data)
    def update(self,data):
        for key,val in data.items():
            if isinstance(val,Increment): self.db.rows[self.path][key]=self.db.rows[self.path].get(key,0)+val.n
            else: self.db.rows[self.path][key]=val

class Collection:
    def __init__(self,db,path,filter=None): self.db=db;self.path=path;self.filter=filter
    def document(self,id=None):
        if id is None: id="generated-"+str(len(self.db.rows))
        return Ref(self.db,self.path+"/"+id)
    def where(self,filter):
        f=filter if isinstance(filter,tuple) else (filter.field_path,filter.op_string,filter.value)
        return Collection(self.db,self.path,f)
    def stream(self):
        for key,val in list(self.db.rows.items()):
            if key.startswith(self.path+"/") and key.count("/")==self.path.count("/")+1 and (not self.filter or val.get(self.filter[0])==self.filter[2]):
                yield Snap(Ref(self.db,key))

class Tx:
    def __init__(self): self.wrote=False
    def set(self,ref,data): self.wrote=True;ref.set(data)
    def create(self,ref,data): self.wrote=True;ref.create(data)
    def update(self,ref,data): self.wrote=True;ref.update(data)

class DB:
    def __init__(self,rows): self.rows=rows
    def collection(self,name): return Collection(self,name)
    def transaction(self): return Tx()

def jpg():
    f=io.BytesIO();Image.new("RGB",(20,20),"green").save(f,"JPEG")
    return base64.b64encode(f.getvalue()).decode()

class EndpointTests(unittest.TestCase):
    def setUp(self):
        self.c={"uid":"c","role":"citizen","name":"Reporter"}
        self.o={"uid":"o","role":"officer","name":"Officer"}
        self.a={"uid":"a","role":"admin","name":"Admin"}
        self.n={"uid":"n","role":"citizen","name":"Neighbour"}
        self.db=DB({"users/"+x["uid"]:{**x,"points":0} for x in (self.c,self.o,self.a,self.n)})
        self.db.rows["complaints/r"]={"status":PENDING,"title":"Road hole","category":"Road Issues",
                                     "latitude":18.5,"longitude":73.8,"userId":"c","published":False,"appreciationCount":0}
        self.gps=api.GPS(latitude=18.5,longitude=73.8,accuracy=10)
        self.feed=api.FeedLocation(mode="live",latitude=18.5,longitude=73.8)
        for p in [patch.object(api,"db",return_value=self.db),patch.object(api.firestore,"transactional",lambda f:f),
                  patch.object(api.firestore,"Increment",Increment),patch.object(api,"save_photo",side_effect=lambda complaint_id,kind,data: f"cloudinary:civic/{complaint_id}/{kind}-"+"a"*32)]:
            p.start();self.addCleanup(p.stop)

    def test_full_workflow(self):
        self.assertEqual(api.community(self.feed,self.n),[])
        api.assign("r",api.Assign(officerId="o"),self.a)
        with self.assertRaises(HTTPException): api.arrive("r",self.gps,{"uid":"bad","role":"officer"})
        api.arrive("r",self.gps,self.o)
        proof=api.Proof(**self.gps.model_dump(),capture=self.gps,photo=jpg(),remarks="Road repaired")
        api.submit("r",proof,self.o)
        self.assertEqual(api.community(self.feed,self.n),[])
        review=api.Review(confirmed=True,title="Pothole repaired",summary="Road resurfaced and verified.")
        api.approve("r",review,self.a)
        with self.assertRaises(HTTPException): api.approve("r",review,self.a)
        self.assertEqual(self.db.rows["users/c"]["points"],30)
        self.assertEqual(self.db.rows["users/o"]["points"],45)
        self.assertEqual(self.db.rows["users/a"]["points"],35)
        post=api.community(self.feed,self.n)[0]
        self.assertNotIn("userId",post);self.assertNotIn("latitude",post)
        self.assertEqual(api.community(api.FeedLocation(mode="live",latitude=19,longitude=74),self.n),[])
        self.assertIn("users/c/notifications/r-resolved",self.db.rows)
        self.assertTrue(api.appreciate("r",self.feed,self.n)["added"])
        self.assertFalse(api.appreciate("r",self.feed,self.n)["added"])
        self.assertEqual(self.db.rows["users/c"]["points"],32)
        self.assertEqual(self.db.rows["users/o"]["points"],48)
        with self.assertRaises(HTTPException):api.appreciate("r",self.feed,self.c)
        self.assertEqual(api.leaderboard("officer",self.n)[0]["points"],48)

    def test_new_complaint_private_and_ai(self):
        new=api.create_report(api.Report(**self.gps.model_dump(),title="Another road hole",description="Pothole near school",category="Road Issues"),self.c)
        doc=self.db.rows["complaints/"+new["id"]]
        self.assertEqual(doc["status"],PENDING)
        self.assertEqual(doc["possibleDuplicateId"],"r")
        self.assertEqual(doc["priority"],"High")
        self.assertFalse(doc["published"])
        self.assertEqual(self.db.rows["users/c"]["points"],0)
        self.assertEqual(api.community(self.feed,self.n),[])
        with self.assertRaises(HTTPException):api.create_report(api.Report(**self.gps.model_dump(),title="Wrong role",description="Another road hole",category="Road Issues"),self.o)

    def test_wrong_gps_and_rework(self):
        api.assign("r",api.Assign(officerId="o"),self.a)
        with self.assertRaises(HTTPException):api.arrive("r",api.GPS(latitude=19,longitude=73.8,accuracy=10),self.o)
        api.arrive("r",self.gps,self.o)
        with self.assertRaises(HTTPException):api.submit("r",api.Proof(**self.gps.model_dump(),capture=api.GPS(latitude=19,longitude=73.8,accuracy=10),photo=jpg(),remarks="Fixed"),self.o)
        api.submit("r",api.Proof(**self.gps.model_dump(),capture=self.gps,photo=jpg(),remarks="Fixed"),self.o)
        api.send_back("r","rework",api.Reason(reason="Photo needs clearer proof"),self.a)
        self.assertEqual(self.db.rows["complaints/r"]["status"],REWORK)
        self.assertEqual(self.db.rows["users/o"]["points"],0)
        self.assertEqual(api.community(self.feed,self.n),[])

    def test_officer_creation_role_guard(self):
        req=api.Officer(name="New officer",email="officer@example.com",password="password123",department="Road Issues",area="Ward 1")
        with self.assertRaises(HTTPException) as ctx:api.create_officer(req,self.c)
        self.assertEqual(ctx.exception.status_code,403)

    def test_private_home_mode(self):
        with self.assertRaises(HTTPException):api.community(api.FeedLocation(mode="home"),self.n)
        self.assertEqual(api.community(api.FeedLocation(mode="home"),{**self.n,"homeLat":18.5,"homeLng":73.8}),[])

    def test_private_cloudinary_photo_roles_and_radius(self):
        d=self.db.rows["complaints/r"]
        d["imagePath"]="cloudinary:civic/r/before-"+"b"*32
        d["afterPhotoPath"]="cloudinary:civic/r/after-"+"a"*32
        d["assignedOfficerId"]="o"
        d["status"]=REVIEW
        with patch.object(api.media,"download_photo",return_value=b"jpeg") as downloader:
            self.assertEqual(api.complaint_photo("r","before",self.c).body,b"jpeg")
            self.assertEqual(api.complaint_photo("r","after",self.o).body,b"jpeg")
            self.assertEqual(api.complaint_photo("r","after",self.a).body,b"jpeg")
            for who,kind in ((self.n,"before"),(self.c,"after"),({"uid":"bad","role":"officer"},"before")):
                with self.assertRaises(HTTPException) as ctx:api.complaint_photo("r",kind,who)
                self.assertEqual(ctx.exception.status_code,404)
            self.assertEqual(downloader.call_count,3)
            with self.assertRaises(HTTPException):api.community_photo("r",self.feed,self.n)
            d.update(status=RESOLVED,published=True)
            self.assertEqual(api.complaint_photo("r","after",self.c).body,b"jpeg")
            self.assertEqual(api.community_photo("r",self.feed,self.n).body,b"jpeg")
            with self.assertRaises(HTTPException):api.community_photo("r",api.FeedLocation(mode="live",latitude=19,longitude=74),self.n)
            self.assertEqual(downloader.call_count,5)
            d["afterPhotoPath"]="civic/r/after-old-firebase.jpg"
            with self.assertRaises(HTTPException):api.community_photo("r",self.feed,self.n)
            d["afterPhotoPath"]="cloudinary:civic/different/after-"+"a"*32
            with self.assertRaises(HTTPException):api.complaint_photo("r","after",self.a)

    def test_before_photo_reference_and_upload_failure(self):
        report=api.Report(**self.gps.model_dump(),title="Road damaged",description="Road near school",category="Road Issues",photo=jpg())
        result=api.create_report(report,self.c)
        stored=self.db.rows["complaints/"+result["id"]]["imagePath"]
        self.assertTrue(api.media.matches(stored,result["id"],"before"))
        rows=len(self.db.rows)
        with patch.object(api,"save_photo",side_effect=HTTPException(503,"Cloudinary failed")):
            with self.assertRaises(HTTPException):api.create_report(report,self.c)
        self.assertEqual(rows,len(self.db.rows))

    def test_ai_preview_and_idempotency(self):
        preview=api.ai_analyze(api.AnalyzeIssue(text="सड़क पर गड्ढा है",language="hi",photo=jpg()),self.c)
        self.assertEqual(preview["category"],"Road Issues")
        self.assertNotIn("hash",preview["photoQuality"])
        self.assertEqual(len(self.db.rows),5)
        with self.assertRaises(HTTPException):api.ai_analyze(api.AnalyzeIssue(text="road pothole"),self.o)
        req=api.Report(**self.gps.model_dump(),title="Damaged road",description="Pothole near school",category="Road Issues",requestId="unique-request-001")
        first=api.create_report(req,self.c)
        second=api.create_report(req,self.c)
        self.assertTrue(second["reused"])
        self.assertEqual(first["id"],second["id"])
        self.assertIn("dueAt",self.db.rows["complaints/"+first["id"]])
        self.assertNotEqual(first["id"],api.create_report(req,self.n)["id"])

    def test_reopen_feedback_and_no_double_award(self):
        api.assign("r",api.Assign(officerId="o"),self.a)
        proof=api.Proof(**self.gps.model_dump(),capture=self.gps,photo=jpg(),remarks="Road repaired")
        review=api.Review(confirmed=True,title="Road repaired",summary="Verified repair")
        api.arrive("r",self.gps,self.o)
        api.submit("r",proof,self.o)
        api.approve("r",review,self.a)
        api.feedback("r",api.Feedback(rating=4,comment="Good work"),self.c)
        with self.assertRaises(HTTPException):api.feedback("r",api.Feedback(rating=2),self.n)
        self.assertEqual(api.admin_analytics(self.a)["avgRating"],4)
        self.assertEqual(len(api.community(self.feed,self.n)),1)
        api.reopen("r",api.Reason(reason="The problem returned"),self.c)
        self.assertEqual(api.community(self.feed,self.n),[])
        self.assertEqual(self.db.rows["complaints/r"]["status"],REWORK)
        api.assign("r",api.Assign(officerId="o"),self.a)
        api.arrive("r",self.gps,self.o)
        api.submit("r",proof,self.o)
        api.approve("r",review,self.a)
        self.assertEqual(self.db.rows["users/c"]["points"],30)
        self.assertEqual(self.db.rows["users/o"]["points"],45)
        with self.assertRaises(HTTPException):api.reopen("r",api.Reason(reason="Still damaged"),self.c)

    def test_admin_decision_support(self):
        self.db.rows["users/o"].update(department="Road Issues",area="Ward 1")
        self.db.rows["complaints/r"].update(location="Ward 1 school",createdAt=1000,dueAt=2000)
        self.assertEqual(api.recommendations("r",self.a)[0]["id"],"o")
        self.assertEqual(api.admin_analytics(self.a)["overdue"],1)
        with self.assertRaises(HTTPException):api.admin_analytics(self.c)
        with self.assertRaises(HTTPException):api.recommendations("r",self.o)
        with self.assertRaises(HTTPException):api.escalate("r",api.Reason(reason="Dangerous road"),self.c)
        api.escalate("r",api.Reason(reason="Dangerous road"),self.a)
        self.assertEqual(self.db.rows["complaints/r"]["priority"],"Critical")
        self.assertEqual(self.db.rows["complaints/r"]["dueAt"],2000)

    def test_photo_validation(self):
        data=api.encode_photo(jpg())
        self.assertTrue(data.startswith(b"\xff\xd8"))
        with self.assertRaises(HTTPException):api.encode_photo("not image")

if __name__=="__main__": unittest.main()
