from pathlib import Path
import joblib
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import Pipeline

TRAINING_DATA = [
    # Roads
    ("huge pothole on main road causing bike accidents", "Roads"),
    ("road surface broken and damaged near chowk", "Roads"),
    ("speed breaker missing near school highway", "Roads"),
    ("footpath tiles broken and uneven for walking", "Roads"),
    ("tar washed away road full of gravel and cracks", "Roads"),
    # Waste Management
    ("garbage pile not collected since 4 days", "Waste Management"),
    ("dustbin overflowing with bad smell on street", "Waste Management"),
    ("trash dumped openly near market area", "Waste Management"),
    ("dead animal waste lying on roadside", "Waste Management"),
    ("dirty plastic waste clogging colony corner", "Waste Management"),
    # Water Supply
    ("drinking water pipeline leaking heavily", "Water Supply"),
    ("no water supply in our ward since morning", "Water Supply"),
    ("muddy and contaminated tap water coming", "Water Supply"),
    ("broken water valve flooding the lane", "Water Supply"),
    ("low water pressure in apartment society", "Water Supply"),
    # Electrical
    ("street light not working dark road at night", "Electrical"),
    ("electric pole wire hanging dangerously low", "Electrical"),
    ("transformer sparking near residential gate", "Electrical"),
    ("frequent power cut in our street", "Electrical"),
    ("broken streetlight pole bent after rain", "Electrical"),
    # Drainage
    ("drainage blocked sewage overflowing on road", "Drainage"),
    ("open manhole cover dangerous for pedestrians", "Drainage"),
    ("gutter choked dirty water entering houses", "Drainage"),
    ("rainwater logging due to blocked storm drain", "Drainage"),
    ("sewer line leakage creating mosquito breeding", "Drainage"),
]


def train_and_save():
    texts = [t for t, _ in TRAINING_DATA]
    labels = [l for _, l in TRAINING_DATA]

    pipeline = Pipeline([
        ("tfidf", TfidfVectorizer(ngram_range=(1, 2), stop_words="english")),
        ("clf", LogisticRegression(max_iter=1000)),
    ])

    pipeline.fit(texts, labels)

    model_path = Path(__file__).parent / "classifier.joblib"
    joblib.dump(pipeline, model_path)
    print(f"Model saved successfully to: {model_path}")


if __name__ == "__main__":
    train_and_save()
