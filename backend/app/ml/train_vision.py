"""Train optional local image classifier from a licensed/own dataset, organized in category folders.
Run: python -m app.ml.train_vision path/to/dataset
"""
import argparse,io
from pathlib import Path
from PIL import Image,ImageOps
import joblib
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.svm import SVC
from sklearn.model_selection import train_test_split
from sklearn.metrics import classification_report
from ..advanced_ai import visual_vector, VISION_PATH
from ..workflow import CATEGORIES

def train(root):
    X=[];y=[]
    for label in CATEGORIES:
        folder=root/label
        if not folder.exists():continue
        examples=[]
        for f in folder.iterdir():
            if f.suffix.lower() not in (".jpg",".jpeg",".png",".webp"):continue
            try:
                with Image.open(f) as im:
                    image=ImageOps.exif_transpose(im).convert("RGB");image.thumbnail((1280,1280))
                    buf=io.BytesIO();image.save(buf,"JPEG");examples.append(visual_vector(buf.getvalue()))
            except (OSError,ValueError):print("Skipping invalid image:",f.name)
        if len(examples)<10:raise ValueError(f"{label}: use at least 10 distinct images, preferably hundreds.")
        X.extend(examples);y.extend([label]*len(examples))
    if len(set(y))<2:raise ValueError("Provide at least two category folders containing labeled images.")
    a,b,c,d=train_test_split(X,y,test_size=.25,random_state=42,stratify=y)
    model=Pipeline([("scale",StandardScaler()),("svm",SVC(probability=True,class_weight="balanced",random_state=42))])
    model.fit(a,c)
    print(classification_report(d,model.predict(b),zero_division=0))
    joblib.dump(model,VISION_PATH);print("Saved",VISION_PATH)
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("dataset",type=Path);train(p.parse_args().dataset)
