# Rafiq — Non-Pharmacological Recommendation System (Voice AI) From-Scratch Guide

> **Knowledge Sources (Dual Engine):** Trusted **MedlinePlus RAG** (`pgvector`, 30,196 medical cards in AI's isolated read-only store — zero access to Node's 21-table PostgreSQL) **AND** Kaggle [`itachi9604/disease-symptom-description-dataset`](https://www.kaggle.com/datasets/itachi9604/disease-symptom-description-dataset) for structured non-pharmacological precautions.  
> **UI Surface:** **Voice Assistant (`اسأل مساعدك`) chat only** — elder speaks symptoms in Arabic or English and receives a clinically safe **Non-Pharmacological Precaution Card** inside the chat (no separate screen required).  
> **Estimated Time:** **2–3 days (~12–16 hours)** end-to-end.  
> **Database Changes Needed?** **Zero** — uses the existing `VoiceInteraction` log table in Node's PostgreSQL (AI's `pgvector` MedlinePlus cards sit in its own isolated read-only vector DB/schema).

---

## 1. What You Are Building (In Plain Words)

Older adults frequently tell Rafiq how they feel in everyday Egyptian Arabic:
- *«عندي صداع ودوخة خفيفة»* (I have a headache and mild dizziness)
- *«معدتي تعبانة وعندي حموضة بعد الأكل»* (My stomach hurts and I have acidity after eating)
- *«صدري بيوجعني ومش قادر آخد نفسي»* (My chest hurts and I can't breathe)

Instead of giving a generic chat reply — or dangerously prescribing medication — Rafiq runs a **3-Stage Safe Non-Pharmacological Recommendation Pipeline**:

1. **Stage 1 — Red-Flag Emergency Gate (`< 800 ms`):** Checks high-severity symptoms (`chest_pain`, `breathlessness`, `coma`, `weakness_of_one_body_side`, `altered_sensorium`, fainting, severe dizziness). If detected, **stop immediately** and return `intent: "EMERGENCY"` so the Flutter app opens `EmergencyScreen` (SOS + Call 123).
2. **Stage 2 — Dual Knowledge Retrieval (`Kaggle Dataset` + `MedlinePlus RAG`):**
   - **Kaggle `itachi9604` Dataset** (`dataset.csv`, `Symptom-severity.csv`, `symptom_precaution.csv`): Maps the elder's spoken Arabic/English symptoms to the ~132 canonical symptom tokens and retrieves `Precaution_1..4` cleanly as structured comfort steps.
   - **MedlinePlus RAG (`pgvector`, 30,196 cards):** Grounds explanatory self-care context and medical citations in verified NIH/MedlinePlus summaries stored in AI's own isolated read-only vector schema (never touching Node's 21-table PostgreSQL DB).
3. **Stage 3 — Non-Pharmacological Safety Filter + Arabic Warm Formatting:** Strips any drug/prescription language, formats the 3–4 non-drug comfort precautions into warm, clear Arabic (rest, hydration, posture, avoiding triggers, checking vitals, consulting the doctor), attaches citations and a mandatory medical disclaimer, and returns a structured **`SYMPTOM_GUIDANCE`** card to `VoiceAssistantScreen`.

### Clinical Safety Boundary (`OS-1` & `NFR-7`)

| Allowed (Non-Pharmacological Guidance) | Strictly Forbidden |
|---|---|
| Rest, hydration, warm/cool compress, light meals | Naming, recommending, or adjusting **any drug or dosage** |
| Posture & lifestyle precautions (e.g., avoid sudden standing, reduce salt/spicy food) | Stating a definitive diagnosis (*"You have Disease X"*) |
| Checking home vitals (blood pressure / blood sugar) if available | Delaying emergency care when red-flag symptoms appear |
| Advising to call family caregiver (`فاطمة`) or treating doctor (`د. كريم منصور`) | Replacing a physician consultation |

---

## 2. How the Request Flows (Voice Assistant Chat Only)

```mermaid
flowchart LR
    F["Flutter App (اسأل مساعدك Chat)"] -->|"1. Audio or Arabic Text"| N["Node.js Backend (POST /api/voice/interact)"]
    N -->|"2. Forward + Elder Context"| AI["FastAPI AI Service (POST /ai/process-voice)"]
    AI -->|"3. Red-Flag Check (< 800ms)"| RF{"High-Risk Symptom?"}
    RF -->|"YES"| EMG["Return intent: EMERGENCY -> Open SOS Screen"]
    RF -->|"NO"| REC["Kaggle Non-Pharmacological Engine (/ai/recommend-precautions)"]
    REC -->|"4. Precaution_1..4 + Disclaimer"| AI
    AI -->|"5. intent: SYMPTOM_GUIDANCE + TTS Audio"| N
    N -->|"6. Log VoiceInteraction"| F
```

---

## 3. Understanding the Kaggle Dataset (`itachi9604`)

Download the 4 CSV files from [https://www.kaggle.com/datasets/itachi9604/disease-symptom-description-dataset](https://www.kaggle.com/datasets/itachi9604/disease-symptom-description-dataset) and place them inside `rafiq-ai-service/data/kaggle_symptoms/`:

| CSV File | Columns | Role in Rafiq |
|---|---|---|
| `dataset.csv` | `Disease`, `Symptom_1` .. `Symptom_17` (~4,920 rows, 41 conditions) | Trains a lightweight, explainable multi-class classifier (e.g., Logistic Regression / Random Forest / TF-IDF Cosine Similarity) mapping symptom sets → condition cluster. |
| `Symptom-severity.csv` | `Symptom`, `weight` (`1` to `7`) | Computes aggregate severity score & powers the **Red-Flag Gate** (weight `>= 6` or explicit cardiac/respiratory/neuro red flags → escalate). |
| `symptom_precaution.csv` | `Disease`, `Precaution_1`, `Precaution_2`, `Precaution_3`, `Precaution_4` | Source of the **4 non-pharmacological precautions** per condition (filtered to remove any raw medication mentions like `"take medicine"` → replaced with `"استشر طبيبك قبل تناول أي دواء"`). |
| `symptom_Description.csv` | `Disease`, `Description` | Used internally for context/logging and optional plain-language education — **never** presented as a confirmed diagnosis to the elder. |

---

## 4. Exact API Contract (FastAPI + Node.js + Flutter Chat Card)

### 4.1 Internal FastAPI Endpoint: `POST /ai/recommend-precautions`
*(Called directly by `POST /ai/process-voice` whenever the NLU classifies a spoken utterance as `SYMPTOM_GUIDANCE`, and also testable standalone via Swagger at `http://localhost:8000/docs`.)*

#### Request JSON
```json
{
  "user_id": "elder_nadia",
  "transcript": "عندي صداع ودوخة خفيفة من الصبح",
  "extracted_symptoms": ["headache", "dizziness"],
  "language": "ar",
  "elder_context": {
    "first_name": "نادية",
    "chronic_conditions": ["ضغط الدم", "السكري من النوع الثاني"],
    "treating_doctor_name": "د. كريم منصور"
  }
}
```

#### Response JSON (Mild / Moderate — Safe Non-Pharmacological Card)
```json
{
  "red_flag_detected": false,
  "severity_level": "moderate",
  "severity_score": 7,
  "matched_symptoms": ["headache", "dizziness"],
  "precautions_ar": [
    "استرح في مكان هادئ ومُعتدل الإضاءة وتجنّب الوقوف المفاجئ",
    "اشرب كوباً من الماء ببطء لتجنّب الجفاف",
    "قِس ضغط الدم أو السكر إذا كان الجهاز متاحاً لديك",
    "تواصل مع عائلتك أو طبيبك (د. كريم منصور) إذا استمر الصداع أو زادت الدوخة"
  ],
  "precautions_en": [
    "Rest in a quiet, softly lit room and avoid standing up suddenly",
    "Sip a glass of water slowly to stay hydrated",
    "Check your blood pressure or blood sugar if a home monitor is available",
    "Contact your family or doctor (Dr. Karim Mansour) if symptoms persist"
  ],
  "disclaimer_ar": "هذه إرشادات غير دوائية للراحة فقط ولا تُغني عن استشارة الطبيب.",
  "disclaimer_en": "These are non-pharmacological comfort precautions only and do not replace medical advice.",
  "recommended_action": "SHOW_SYMPTOM_GUIDANCE"
}
```

#### Response JSON (Red-Flag Escalation — Immediate SOS)
If the elder says *«صدري بيوجعني ومش قادر آخد نفسي»* (`chest_pain`, `breathlessness`):
```json
{
  "red_flag_detected": true,
  "severity_level": "critical",
  "severity_score": 11,
  "matched_symptoms": ["chest_pain", "breathlessness"],
  "precautions_ar": [
    "اجلس في وضع مريح وحاول التنفس بهدوء — سأفتح لك شاشة الطوارئ الآن للاتصال بعائلتك أو الإسعاف 123."
  ],
  "precautions_en": [
    "Sit down comfortably and stay calm — opening Emergency Help now to alert your family or 123 EMS."
  ],
  "disclaimer_ar": "أعراض طارئة تستدعي تدخلاً طبياً فورياً.",
  "disclaimer_en": "Urgent symptoms require immediate medical attention.",
  "recommended_action": "OPEN_EMERGENCY"
}
```

### 4.2 How `POST /ai/process-voice` Wraps This for Flutter `VoiceAssistantScreen`
When `POST /ai/process-voice` handles a symptom utterance, it returns the standard `AiVoiceApiResponse` envelope with `intent: "SYMPTOM_GUIDANCE"` (or `intent: "EMERGENCY"` if `red_flag_detected == true`):

```json
{
  "transcript": "عندي صداع ودوخة خفيفة من الصبح",
  "intent": "SYMPTOM_GUIDANCE",
  "entities": {
    "symptoms": ["headache", "dizziness"],
    "severity_level": "moderate",
    "red_flag_detected": false
  },
  "client_action": {
    "type": "SHOW_SYMPTOM_GUIDANCE",
    "severity_level": "moderate",
    "precautions_ar": [
      "استرح في مكان هادئ ومُعتدل الإضاءة وتجنّب الوقوف المفاجئ",
      "اشرب كوباً من الماء ببطء لتجنّب الجفاف",
      "قِس ضغط الدم أو السكر إذا كان الجهاز متاحاً لديك",
      "تواصل مع عائلتك أو طبيبك (د. كريم منصور) إذا استمر الصداع أو زادت الدوخة"
    ],
    "precautions_en": [
      "Rest in a quiet, softly lit room and avoid standing up suddenly",
      "Sip a glass of water slowly to stay hydrated",
      "Check your blood pressure or blood sugar if a home monitor is available",
      "Contact your family or doctor (Dr. Karim Mansour) if symptoms persist"
    ],
    "disclaimer_ar": "هذه إرشادات غير دوائية للراحة فقط ولا تُغني عن استشارة الطبيب.",
    "disclaimer_en": "These are non-pharmacological comfort precautions only and do not replace medical advice.",
    "show_call_family_cta": true,
    "show_nearby_hospital_cta": true
  },
  "response_text": "سلامتك يا حجة نادية! إليك بعض الخطوات البسيطة وغير الدوائية لراحتك الآن: استرح في مكان هادئ، اشرب كوب ماء ببطء، وتواصل مع طبيبك إذا استمرت الأعراض.",
  "dose_logged": false,
  "next_dose_time": null,
  "audio_url": "https://ai.rafiq-care.com/audio/tts_sym_441a.mp3"
}
```

---

## 5. Step-by-Step Build Guide (Python FastAPI + Kaggle CSVs)

### Step 1 — Install Dependencies
Inside your existing `rafiq-ai-service/` virtual environment:
```powershell
pip install pandas scikit-learn joblib fastapi uvicorn pydantic
```

### Step 2 — Train & Export the Lightweight Symptom Matcher (`train_symptom_model.py`)
```python
import joblib
import pandas as pd
from sklearn.feature_extraction.text import CountVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import Pipeline

df = pd.read_csv("data/kaggle_symptoms/dataset.csv")
symptom_cols = [c for c in df.columns if c.startswith("Symptom_")]

def row_to_tokens(row):
    tokens = []
    for col in symptom_cols:
        val = str(row[col]).strip().lower().replace(" ", "_")
        if val and val != "nan":
            tokens.append(val)
    return " ".join(tokens)

X = df.apply(row_to_tokens, axis=1)
y = df["Disease"].str.strip()

pipeline = Pipeline([
    ("vec", CountVectorizer(token_pattern=r"[^\s]+")),
    ("clf", LogisticRegression(max_iter=500)),
])
pipeline.fit(X, y)

joblib.dump(pipeline, "data/kaggle_symptoms/symptom_model.joblib")
print(f"Trained on {len(df)} rows across {y.nunique()} conditions.")
```

### Step 3 — Red-Flag Gate + Non-Pharmacological Precaution Filter (`symptom_recommender.py`)
```python
import joblib
import pandas as pd

RED_FLAG_SYMPTOMS = {
    "chest_pain",
    "breathlessness",
    "coma",
    "weakness_of_one_body_side",
    "altered_sensorium",
    "slurred_speech",
    "blood_in_sputum",
    "acute_liver_failure",
    "fast_heart_rate",
}

# Phrases to sanitize so NO drug/medication advice leaks from raw Kaggle rows
BLOCKED_DRUG_WORDS = ("medication", "medicine", "drug", "pill", "tablet", "antibiotic", "antacid", "syrup")

class NonPharmacologicalRecommender:
    def __init__(self, data_dir="data/kaggle_symptoms"):
        self.model = joblib.load(f"{data_dir}/symptom_model.joblib")
        sev_df = pd.read_csv(f"{data_dir}/Symptom-severity.csv")
        self.severity = {
            str(r["Symptom"]).strip().lower().replace(" ", "_"): int(r["weight"])
            for _, r in sev_df.iterrows()
        }
        prec_df = pd.read_csv(f"{data_dir}/symptom_precaution.csv")
        self.precautions = {}
        for _, r in prec_df.iterrows():
            disease = str(r["Disease"]).strip()
            steps = [
                str(r[f"Precaution_{i}"]).strip()
                for i in range(1, 5)
                if pd.notna(r[f"Precaution_{i}"]) and str(r[f"Precaution_{i}"]).strip()
            ]
            self.precautions[disease] = [self._sanitize(s) for s in steps]

    def _sanitize(self, text: str) -> str:
        low = text.lower()
        if any(word in low for word in BLOCKED_DRUG_WORDS):
            return "Consult your doctor before taking or changing any medication"
        return text

    def recommend(self, symptoms: list[str]) -> dict:
        clean = [s.strip().lower().replace(" ", "_") for s in symptoms if s.strip()]
        score = sum(self.severity.get(s, 2) for s in clean)
        is_red_flag = any(s in RED_FLAG_SYMPTOMS for s in clean) or score >= 14

        if is_red_flag:
            return {
                "red_flag_detected": True,
                "severity_level": "critical",
                "severity_score": score,
                "matched_symptoms": clean,
                "precautions_en": [
                    "Sit down comfortably and stay calm — opening Emergency Help now to alert your family or 123 EMS."
                ],
                "recommended_action": "OPEN_EMERGENCY",
            }

        predicted_cluster = self.model.predict([" ".join(clean)])[0]
        steps = self.precautions.get(
            predicted_cluster,
            ["Rest comfortably", "Drink water slowly", "Consult your doctor if symptoms persist"],
        )
        # Note: translate `steps` to warm Arabic via a curated lookup table or Gemini (temperature=0)
        return {
            "red_flag_detected": False,
            "severity_level": "moderate" if score >= 7 else "mild",
            "severity_score": score,
            "matched_symptoms": clean,
            "precautions_en": steps[:4],
            "recommended_action": "SHOW_SYMPTOM_GUIDANCE",
        }
```

### Step 4 — Arabic Symptom Normalization Table (Egyptian Colloquial → Kaggle Tokens)
Before calling `recommend()`, map spoken Arabic symptom phrases to the exact Kaggle token names (e.g., via a fast dictionary + LLM fallback with `temperature=0`):

| Spoken Egyptian Arabic / MSA | Canonical Kaggle Token |
|---|---|
| صداع / دماغي بتوجعني | `headache` |
| دوخة / دايخ | `dizziness` |
| حموضة / حرقان في المعدة | `acidity` |
| ألم في المعدة / بطني بتوجعني | `stomach_pain` |
| كحة / سعال | `cough` |
| إرهاق / تعب عام / همدان | `fatigue` |
| ألم في المفاصل / ركبتي بتوجعني | `joint_pain` |
| ألم في الصدر / صدري بيوجعني *(Red Flag)* | `chest_pain` |
| ضيق تنفس / مش قادر آخد نفسي *(Red Flag)* | `breathlessness` |

---

## 6. Testing Checklist (Before Demo)

- [ ] **Red-Flag Escalation (`< 800 ms`):** Speaking *«صدري بيوجعني ومش قادر أتنفس»* returns `red_flag_detected: true`, `intent: "EMERGENCY"`, and `recommended_action: "OPEN_EMERGENCY"` without delay.
- [ ] **Mild Symptom Card:** Speaking *«عندي صداع ودوخة خفيفة»* returns `intent: "SYMPTOM_GUIDANCE"` with 3–4 non-drug Arabic precautions + mandatory disclaimer.
- [ ] **Zero Drug Leakage:** Audit all 41 rows of `symptom_precaution.csv` through `_sanitize()` to confirm **zero** drug names or *"take medicine"* directives ever appear in the response.
- [ ] **No Diagnosis Claim:** Confirm `response_text` never tells the elder *"أنت مصاب بـ [اسم المرض]"* — it only gives comfort precautions and recommends consulting their doctor.
- [ ] **Offline / Empty Symptom Fallback:** If symptoms are unclear (`extracted_symptoms: []`), respond warmly asking the elder to describe how they feel or offer to call their family caregiver (`فاطمة`).

---

## 7. Graduation Committee Defense Cheat Sheet

- **Q: Why use the Kaggle `Disease Symptom Description` dataset if the app does NOT diagnose diseases?**  
  **A:** *We use the dataset strictly as a structured clinical-precaution knowledge base (`dataset.csv` + `Symptom-severity.csv` + `symptom_precaution.csv`) to retrieve evidence-aligned **non-pharmacological self-care precautions** and **severity weights**. The predicted disease label is kept internal as a routing cluster and is never shown as a diagnosis to the older adult — honoring clinical safety constraints `OS-1` and `NFR-7`.*
- **Q: What happens if an older adult reports a life-threatening symptom like chest pain or stroke signs?**  
  **A:** *A deterministic Red-Flag Gate runs **before** the recommendation model (`< 800 ms`). Any critical symptom (`chest_pain`, `breathlessness`, `weakness_of_one_body_side`, `slurred_speech`) immediately bypasses self-care tips and triggers `intent: "EMERGENCY"` to open the SOS flow and alert Priority #1 family / 123 EMS.*
- **Q: Why put this inside the Voice Assistant chat instead of a complex medical form?**  
  **A:** *Older adults find multi-step symptom checkboxes fatiguing. Speaking naturally in Egyptian Arabic inside `اسأل مساعدك` matches Rafiq's voice-first accessibility philosophy while returning a clear, high-contrast card with 1-tap `اتصل بعائلتي` and `المستشفيات القريبة` actions.*
