"""Local civic NLP, photo screening, decision support. No paid AI API or personal-data export."""
from functools import lru_cache
from pathlib import Path
import re, math, io, logging
from collections import Counter, defaultdict
from PIL import Image, ImageStat, ImageFilter
from .workflow import CATEGORIES, distance_km, RESOLVED, REJECTED

LOG = logging.getLogger(__name__)
SLA_HOURS = {"Critical": 4, "High": 24, "Medium": 72, "Low": 168}
PRIORITY_SCORE = {"Critical": 5, "High": 4, "Medium": 3, "Low": 2}
# Short examples and cue phrases curated for the application's taxonomy; not a benchmark dataset.
EXAMPLES = {
 "Road Issues": ["pothole road damaged broken road footpath", "cracks in road uneven pavement speed breaker", "खड्डा रस्ता खराब रस्त्यावर खड्डे", "सड़क पर गड्ढा टूटी सड़क", "sadak kharab gaddha khadda road", "road repair needed near school"],
 "Water Supply": ["water supply tap pipeline leak low pressure", "drinking water not available dirty water", "पाणी येत नाही पाण्याची गळती", "पानी नहीं आ रहा पाइप लीकेज", "pani nahi aa raha pipe leak", "broken water valve"],
 "Electricity": ["electric pole streetlight power cut wire", "sparking transformer hanging electrical wire", "वीज नाही दिवा बंद विद्युत तार", "बिजली नहीं स्ट्रीट लाइट तार", "bijli nahi street light band", "electrical cable damaged"],
 "Sanitation": ["garbage waste rubbish trash dustbin sewage drainage gutter", "dirty street overflowing waste blocked drain", "कचरा गटार नाली घाण", "कचरा नाली गंदगी सफाई", "kachra nala safai garbage", "sewage manhole blocked"],
 "Public Safety": ["unsafe building collapse fire accident open hazard", "danger dangerous public safety emergency", "धोकादायक आग अपघात सुरक्षा", "खतरा आग दुर्घटना सुरक्षा", "khatra aag accident", "unsafe public place"],
 "Healthcare": ["health clinic hospital medical medicine", "public hospital unavailable doctor", "रुग्णालय दवाखाना औषध", "अस्पताल दवा डॉक्टर", "aspatal doctor dava", "health centre service"],
 "Education": ["school classroom education broken bench books", "school building teaching issue", "शाळा वर्ग शिक्षण", "स्कूल कक्षा शिक्षा", "school class shiksha", "school facility issue"],
 "Transport": ["bus stop bus schedule public transport station", "bus shelter route waiting long delay", "बस थांबा वाहतूक", "बस स्टॉप परिवहन", "bus stop bus nahi", "public bus delay"],
 "Parks & Recreation": ["park garden playground play equipment trees", "broken swing garden maintenance", "उद्यान बाग खेळाचे मैदान", "पार्क बगीचा खेल मैदान", "park bagicha garden", "garden playground repair"],
 "Other": ["general request municipal service suggestion", "other civic question local office", "इतर सूचना सामान्य समस्या", "अन्य सुझाव सामान्य समस्या", "dusri samasya suggestion", "municipal help"],
}
CUES = {
 "Road Issues": ["pothole","broken road","road damage","road hole","footpath","gaddha","khadda","sadak","खड्ड","रस्ता","सड़क","गड्ढ"],
 "Water Supply": ["water supply","water leak","pipeline","tap water","drinking water","pani","पाणी","पानी","गळती"],
 "Electricity": ["streetlight","street light","electric","power cut","transformer","bijli","वीज","बिजली","दिवा","विद्युत"],
 "Sanitation": ["garbage","waste","trash","dustbin","sewage","drain","gutter","manhole","kachra","कचरा","गटार","नाली","गंदगी"],
 "Public Safety": ["fire","collapse","unsafe building","public safety","accident","आग","अपघात","दुर्घटना","खतरा","khatra"],
 "Healthcare": ["hospital","clinic","medicine","doctor","रुग्णालय","दवाखाना","अस्पताल","दवा","aspatal"],
 "Education": ["classroom","school","education","शाळा","स्कूल","शिक्षण","शिक्षा"],
 "Transport": ["bus stop","bus shelter","transport","bus delay","बस थांबा","बस स्टॉप","वाहतूक","परिवहन"],
 "Parks & Recreation": ["park","garden","playground","swing","उद्यान","बाग","पार्क","बगीचा"],
}
CRITICAL=["live wire","sparking","fire","building collapse","open manhole","severe flooding","विद्युत तार","आग","आग लगी","खुला मैनहोल"]
HIGH=["accident","dangerous","contaminated","flood","danger","school","hospital","धोकादायक","खतरा","अपघात","दुर्घटना","अस्पताल","शाळा"]
LOW=["minor","cosmetic","painting","faded","suggestion","किरकोळ","सुझाव"]
DEPARTMENTS = {"Road Issues":"Public Works","Water Supply":"Water Supply Board","Electricity":"Electrical Department","Sanitation":"Sanitation Department","Public Safety":"Public Safety Desk","Healthcare":"Public Health","Education":"Education Department","Transport":"Transport Department","Parks & Recreation":"Parks Department","Other":"Municipal Helpdesk"}
TITLES = {
 "en":{"Road Issues":"Road maintenance needed","Water Supply":"Water supply issue","Electricity":"Electrical service issue","Sanitation":"Sanitation issue","Public Safety":"Public safety concern","Healthcare":"Healthcare service issue","Education":"Education facility issue","Transport":"Transport service issue","Parks & Recreation":"Park maintenance issue","Other":"Civic service issue"},
 "hi":{"Road Issues":"सड़क की समस्या","Water Supply":"पानी की समस्या","Electricity":"बिजली की समस्या","Sanitation":"सफाई की समस्या","Public Safety":"सुरक्षा संबंधी समस्या","Healthcare":"स्वास्थ्य सेवा की समस्या","Education":"शिक्षा सुविधा की समस्या","Transport":"परिवहन की समस्या","Parks & Recreation":"पार्क की समस्या","Other":"नागरिक सेवा की समस्या"},
 "mr":{"Road Issues":"रस्त्याची समस्या","Water Supply":"पाणीपुरवठ्याची समस्या","Electricity":"वीजपुरवठ्याची समस्या","Sanitation":"स्वच्छतेची समस्या","Public Safety":"सुरक्षेची समस्या","Healthcare":"आरोग्य सेवेची समस्या","Education":"शिक्षण सुविधेची समस्या","Transport":"वाहतुकीची समस्या","Parks & Recreation":"उद्यानाची समस्या","Other":"नागरी सेवेची समस्या"}
}
def normalized(text): return " ".join(str(text or "").lower().strip().split())
def contains(text, cue):
    # Latin single-word cues use word boundaries; Devanagari fragments are deliberate stems.
    return bool(re.search(r"(?<![a-z0-9])"+re.escape(cue)+r"(?![a-z0-9])",text)) if cue.isascii() else cue in text

@lru_cache(maxsize=1)
def nlp_model():
    from sklearn.pipeline import Pipeline
    from sklearn.feature_extraction.text import TfidfVectorizer
    from sklearn.linear_model import LogisticRegression
    texts, labels = [], []
    for label, items in EXAMPLES.items():
        texts.extend(items); labels.extend([label]*len(items))
    return Pipeline([("tfidf",TfidfVectorizer(analyzer="char",ngram_range=(2,5),min_df=1)),
                     ("classifier",LogisticRegression(max_iter=400,C=5))]).fit(texts,labels)

def text_prediction(text):
    t=normalized(text)
    scores={label:sum(2 if " " in cue else 1 for cue in cues if contains(t,cue)) for label,cues in CUES.items()}
    ordered=sorted(scores,key=scores.get,reverse=True)
    # A clear keyword match is a transparent rule, not a fabricated confidence number.
    if scores[ordered[0]] and scores[ordered[0]] > scores[ordered[1]]:
        label=ordered[0]
        return label, "keyword-assisted", None
    try:
        model=nlp_model()
        probabilities=model.predict_proba([t])[0]
        index=int(probabilities.argmax())
        confidence=float(probabilities[index])
        if confidence>=.25: return str(model.classes_[index]),"local-tfidf",round(confidence,3)
    except Exception:
        LOG.warning("Local NLP unavailable; using manual category fallback.")
    return "Other","needs-review",None

def photo_features(jpeg):
    with Image.open(io.BytesIO(jpeg)) as img:
        gray=img.convert("L")
        small=gray.resize((9,8))
        px=list(small.getdata())
        bits=sum((1 << (r*8+c)) for r in range(8) for c in range(8) if px[r*9+c]>px[r*9+c+1])
        thumb=gray.copy();thumb.thumbnail((256,256))
        brightness=ImageStat.Stat(thumb).mean[0]
        contrast=ImageStat.Stat(thumb).stddev[0]
        edge=ImageStat.Stat(thumb.filter(ImageFilter.FIND_EDGES)).mean[0]
        warnings=[]
        if min(img.size)<240:warnings.append("Low resolution")
        if brightness<35 or brightness>235:warnings.append("Very dark or very bright")
        if contrast<12 or edge<5:warnings.append("Low detail; retake if issue is not clear")
        return {"hash":f"{bits:016x}","brightness":round(brightness,1),"detail":round(edge,1),"warnings":warnings}

def hash_distance(a,b):
    try:
        if len(a)!=16 or len(b)!=16:return None
        return (int(a,16)^int(b,16)).bit_count()
    except (TypeError,ValueError):return None

def visual_vector(jpeg):
    """Simple reproducible spatial color + edge features for optional trained image classifier."""
    import numpy as np
    with Image.open(io.BytesIO(jpeg)) as im:
        rgb=np.asarray(im.convert("RGB").resize((48,48)),dtype=float)/255.0
    # 4x4 color patches plus RGB histograms and directional edge statistics.
    cells=rgb.reshape(4,12,4,12,3).mean(axis=(1,3)).flatten()
    hist=np.concatenate([np.histogram(rgb[:,:,i],bins=12,range=(0,1))[0]/2304 for i in range(3)])
    gray=rgb.mean(axis=2)
    edges=np.array([np.abs(np.diff(gray,axis=i)).mean() for i in (0,1)])
    return np.concatenate([cells,hist,edges])

VISION_PATH=Path(__file__).parent/"ml"/"vision_classifier.joblib"
@lru_cache(maxsize=1)
def vision_model():
    if not VISION_PATH.exists():return None
    import joblib
    return joblib.load(VISION_PATH) # trusted locally trained artifact only
def vision_predict(jpeg):
    try:
        model=vision_model()
        if model is None:return {"mode":"not-trained","label":None,"confidence":None}
        proba=model.predict_proba([visual_vector(jpeg)])[0]
        idx=int(proba.argmax());label=str(model.classes_[idx]);score=float(proba[idx])
        return {"mode":"trained-local-image-classifier","label":label if label in CATEGORIES and score>=.60 else None,"confidence":round(score,3)}
    except Exception:
        return {"mode":"model-unavailable","label":None,"confidence":None}

def analyze(text, language="en", jpeg=None):
    t=normalized(text)
    category, method, confidence=text_prediction(t)
    priority="Critical" if any(contains(t,k) for k in CRITICAL) else "High" if any(contains(t,k) for k in HIGH) else "Low" if any(contains(t,k) for k in LOW) else "Medium"
    quality=photo_features(jpeg) if jpeg else None
    vision=vision_predict(jpeg) if jpeg else {"mode":"no-image","label":None,"confidence":None}
    # Vision can suggest, not override a clear textual category.
    if category=="Other" and vision.get("label"):
        category=vision["label"];method="image-assisted";confidence=vision["confidence"]
    return {"category":category,"title":TITLES.get(language,TITLES["en"])[category],
            "description":str(text).strip()[:2000], "department":DEPARTMENTS[category],
            "priority":priority,"priorityScore":PRIORITY_SCORE[priority],"slaHours":SLA_HOURS[priority],
            "method":method,"confidence":confidence,"photoQuality":quality,"vision":vision}

def text_similarity(a,b):
    def grams(t):
        s=normalized(t); return set(s[i:i+3] for i in range(max(0,len(s)-2)))
    x,y=grams(a),grams(b)
    return len(x&y)/len(x|y) if x and y else 0

def duplicate_candidate(report, candidates):
    best=None
    for rid,d in candidates:
        if d.get("status") in (RESOLVED,REJECTED) or d.get("latitude") is None or d.get("longitude") is None:continue
        dist=distance_km(report["latitude"],report["longitude"],d["latitude"],d["longitude"])*1000
        if dist>50:continue
        txt=text_similarity(report["title"]+" "+report["description"],str(d.get("title",""))+" "+str(d.get("description","")))
        hd=hash_distance(report.get("hash"),d.get("beforeHash"))
        same_category=report["category"]==d.get("category")
        if not same_category and txt<.45 and (hd is None or hd>8):continue
        score=(1-dist/50)*.35+txt*.40+(.15 if same_category else 0)+(.10 if hd is not None and hd<=8 else 0)
        item={"id":rid,"distanceM":round(dist,1),"textSimilarity":round(txt,3),"imageHashDistance":hd,"score":round(score,3)}
        if best is None or item["score"]>best["score"]:best=item
    return best

def officer_recommendations(report, officers, reports):
    loads=Counter(d.get("assignedOfficerId") for d in reports if d.get("status") not in (RESOLVED,REJECTED))
    result=[]
    for uid, officer in officers:
        if officer.get("isActive") is False:continue
        department=officer.get("department")==report.get("category")
        area=normalized(officer.get("area"))
        area_match=bool(area and area in normalized(report.get("location")))
        load=loads[uid]
        score=50*department+20*area_match+max(0,30-5*load)
        reasons=["Matching department" if department else "Different department",f"{load} open tasks"]
        if area_match:reasons.append("Matching service area")
        result.append({"id":uid,"name":officer.get("name","Officer"),"department":officer.get("department","Other"),"area":officer.get("area",""),"activeTasks":load,"score":score,"reasons":reasons})
    return sorted(result,key=lambda d:(-d["score"],d["activeTasks"],d["name"]))

def due_at(report):
    if isinstance(report.get("dueAt"),(int,float)):return int(report["dueAt"])
    created=report.get("createdAt")
    if not isinstance(created,(int,float)):return None
    return int(created)+SLA_HOURS.get(report.get("priority"),72)*3600000

def analytics(reports, timestamp):
    statuses=Counter(); categories=Counter(); priorities=Counter(); cells=defaultdict(lambda:{"count":0,"open":0,"overdue":0})
    overdue=[];durations=[];ratings=[];resolved=0;on_time=0;timed=0;critical_open=0
    for rid,d in reports:
        status=d.get("status","Unknown");statuses[status]+=1
        categories[d.get("category","Other")]+=1;priorities[d.get("priority","Medium")]+=1
        due=due_at(d);active=status not in (RESOLVED,REJECTED)
        late=active and due is not None and due<timestamp
        critical_open+=int(active and d.get("priority")=="Critical")
        if late:overdue.append({"id":rid,"title":d.get("title","Untitled"),"priority":d.get("priority","Medium"),"hoursLate":round((timestamp-due)/3600000,1)})
        if status==RESOLVED:
            resolved+=1
            if isinstance(d.get("resolvedAt"),(int,float)) and isinstance(d.get("createdAt"),(int,float)):
                durations.append(max(0,(d["resolvedAt"]-d["createdAt"])/3600000))
                if due is not None:
                    timed+=1
                    if d["resolvedAt"]<=due:on_time+=1
            if isinstance(d.get("rating"),(int,float)):ratings.append(d["rating"])
        lat,lon=d.get("latitude"),d.get("longitude")
        if isinstance(lat,(int,float)) and isinstance(lon,(int,float)):
            key=(math.floor(lat*100)/100+.005,math.floor(lon*100)/100+.005)
            cell=cells[key];cell["count"]+=1;cell["open"]+=int(active);cell["overdue"]+=int(late)
    hotspots=[{"lat":round(k[0],3),"lng":round(k[1],3),**v} for k,v in cells.items()]
    hotspots.sort(key=lambda c:(-c["open"],-c["count"]))
    overdue.sort(key=lambda x:-x["hoursLate"])
    return {"total":len(reports),"resolved":resolved,"active":sum(statuses.values())-statuses[RESOLVED]-statuses[REJECTED],
            "overdue":len(overdue),"critical":critical_open,"statusCounts":dict(statuses),"categories":dict(categories),
            "priorities":dict(priorities),"meanResolutionHours":round(sum(durations)/len(durations),1) if durations else None,
            "onTimePercent":round(on_time/timed*100) if timed else None,"avgRating":round(sum(ratings)/len(ratings),1) if ratings else None,
            "hotspots":hotspots[:30],"overdueCases":overdue[:30]}
