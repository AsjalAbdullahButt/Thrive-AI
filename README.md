# 🌿 Thrive-AI

Your Intelligent Mental Wellness Companion

![Python](https://img.shields.io/badge/Python-3.10+-3776AB?style=flat-square&logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-0.100+-009688?style=flat-square&logo=fastapi&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)
![Status](https://img.shields.io/badge/Status-Final%20Year%20Project-brightgreen?style=flat-square)

> **Thrive-AI** is an AI-powered mental wellness and stress monitoring framework that leverages wearable sensor data and a conversational AI assistant to help users understand, track, and improve their emotional wellbeing — in real time.

---

## 🧠 About The Project

Mental health monitoring has historically been reactive — you seek help *after* a crisis. **Thrive-AI** flips this model.

By fusing **physiological data from wearable sensors** with **natural language interaction through a conversational AI**, Thrive-AI provides a continuous, intelligent, and personalized window into a user's stress and emotional state. The system doesn't just collect data — it *understands* it, surfacing meaningful insights and guided support before problems escalate.

This project was developed as a **Final Year Project** at **FAST-NUCES, Lahore** — representing the intersection of AI/ML, mobile development, and mental health technology.

---

## ✨ Features

### 📊 Real-Time Stress Monitoring

- Processes physiological signals from wearable sensors (e.g., heart rate, GSR, SpO2)
- Continuous stress level inference using trained ML models
- Visual dashboards showing stress trends over time

### 🤖 Conversational AI Assistant

- Empathetic, context-aware chatbot for mental wellness support
- Personalized responses based on the user's current stress profile
- Guided breathing, journaling prompts, and coping strategies

### 📱 Mobile-First Experience

- Sleek Flutter mobile app for iOS & Android
- Intuitive UI with real-time sensor data visualization
- Seamless onboarding and daily check-in flows

### 🔐 Secure & Private

- User data handled with privacy-first architecture
- Sensor data processed and stored securely via backend APIs

---

## 🛠️ Tech Stack

| Component | Technology |
| --- | --- |
| 🧠 ML Framework | Scikit-learn (Random Forest) |
| 📊 Data Processing | Pandas, NumPy |
| 📈 Visualization | Matplotlib |
| 🐍 Language | Python 3.10+ |
| 📦 Model Serialization | joblib |
| 📋 Cross-Validation | Scikit-learn (LOSO) |
| 🗄️ Dataset | WESAD (Wearable Stress & Affect Detection) |

---

## 🚀 Installation & Setup

### Prerequisites

Make sure you have the following installed:

- 🐍 **Python 3.10+**
- 📦 **pip** (package manager)

---

### 🎯 Project Structure

```text
Thrive-AI/
├── ml/
│   ├── train.py              # Main training pipeline (LOSO CV + Random Forest)
│   ├── models/               # Trained models
│   │   ├── rf_model.joblib   # Random Forest classifier
│   │   ├── scaler.joblib     # Feature scaler
│   │   └── metadata.json     # Training metadata & results
│   ├── plots/                # Evaluation visualizations
│   │   ├── confusion_matrix.png
│   │   ├── feature_importance.png
│   │   └── per_subject_accuracy.png
│   ├── reports/              # Evaluation reports
│   │   └── evaluation_report.txt
│   └── notebooks/            # Jupyter notebooks (exploratory analysis)
├── data/
│   ├── raw/
│   │   └── wesad_raw/
│   │       └── WESAD.csv     # Dataset (WESAD: Wearable Stress & Affect Detection)
│   ├── processed/            # Preprocessed data
│   └── features/             # Feature engineering outputs
├── requirements.txt          # Python dependencies
└── README.md
```

---

### 🔧 ML Setup (Train Stress Detection Model)

**1. Clone the repository**

```bash
git clone https://github.com/AsjalAbdullahButt/Thrive-AI.git
cd Thrive-AI
```

**2. Create and activate a virtual environment**

```bash
python -m venv venv

# Windows
venv\Scripts\activate

# macOS / Linux
source venv/bin/activate
```

**3. Install dependencies**

```bash
pip install -r requirements.txt
```

**4. Train the stress detection model**

The training pipeline uses Leave-One-Subject-Out (LOSO) cross-validation with a Random Forest classifier:

```bash
python ml/train.py
```

This will:

- ✅ Load and clean the WESAD.csv dataset
- ✅ Run LOSO cross-validation across 15 subjects
- ✅ Train a Random Forest model on all data
- ✅ Generate evaluation plots (confusion matrix, feature importance, per-subject accuracy)
- ✅ Save model artifacts to `ml/models/`
- ✅ Generate evaluation report to `ml/reports/evaluation_report.txt`

**Output:**

```text
18:40:18 | INFO | Cleaning data: removing duplicate headers...
18:40:18 | INFO | Dataset: 2895 rows | 15 subjects | label counts: {0: 1542, 1: 740, 2: 613}
18:40:22 | INFO | LOSO SUMMARY
18:40:22 | INFO |   Mean Accuracy : 0.649 ± 0.142
18:40:22 | INFO |   Mean Macro F1 : 0.587 ± 0.177
18:40:23 | INFO | All done. Check ml/models/, ml/plots/, ml/reports/
```

---

## 📊 Model Performance

### Leave-One-Subject-Out Cross-Validation Results

- **Mean Accuracy:** 64.9% ± 14.2%
- **Mean Macro F1:** 58.7% ± 17.7%
- **Best Performers:** S16 (91.6%), S15 (82.7%), S9 (84.0%)

### Top Features (by importance)

1. `mean_scl` - Skin conductance level (30.7%)
2. `mean_hr` - Heart rate (17.4%)
3. `hf_power` - High frequency power (11.6%)
4. `sdnn` - RR interval std deviation (10.7%)

---

## 📁 Load and Use the Trained Model

```python
import joblib
import numpy as np

# Load model and scaler
model = joblib.load('ml/models/rf_model.joblib')
scaler = joblib.load('ml/models/scaler.joblib')

# Example: predict stress level from 10 features
features = np.array([[75.13, 351.02, 234.37, 0.69, 0.0, 0.007, 0.0, 0.41, 4.0, 0.16]])
features_scaled = scaler.transform(features)
prediction = model.predict(features_scaled)  # Returns 0 (Low), 1 (Moderate), or 2 (High)

# Get prediction probabilities
probabilities = model.predict_proba(features_scaled)
```

---

## 🔍 Dataset: WESAD

### Citation

Schmidt, P., Reiss, A., Dürichen, R., Marberger, C., & Van Laerhoven, K. (2018).
*Introducing WESAD, a Multimodal Dataset for Wearable Stress and Affect Detection*.
ICMI 2018. [https://doi.org/10.1145/3242969.3242985](https://doi.org/10.1145/3242969.3242985)

### Dataset Details

- 10 physiological features derived from wearable sensors
- 2,895 samples from 15 subjects
- 3 stress labels: Low (0), Moderate (1), High (2)
