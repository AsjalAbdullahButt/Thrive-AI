<div align="center">

# 🌿 Thrive-AI

### *Your Intelligent Mental Wellness Companion*

![Python](https://img.shields.io/badge/Python-3.10+-3776AB?style=flat-square&logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-0.100+-009688?style=flat-square&logo=fastapi&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)
![Status](https://img.shields.io/badge/Status-Final%20Year%20Project-brightgreen?style=flat-square)

> **Thrive-AI** is an AI-powered mental wellness and stress monitoring framework that leverages wearable sensor data and a conversational AI assistant to help users understand, track, and improve their emotional wellbeing — in real time.

---

</div>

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

| Layer | Technology |
|---|---|
| 📱 Mobile Frontend | Flutter (Dart) |
| ⚙️ Backend API | Python, FastAPI |
| 🧠 AI / ML | Scikit-learn / TensorFlow / Custom Models |
| 🗄️ Database | MongoDB Atlas |
| 🔗 Communication | REST APIs |
| 📡 Sensor Integration | Wearable Device SDKs / BLE |

---

## 🚀 Installation & Setup

### Prerequisites

Make sure you have the following installed:

- 🐍 **Python 3.10+**
- 💙 **Flutter SDK 3.x**
- 🍃 **MongoDB Atlas** account (or local MongoDB)
- 📦 **pip** and **pub** (package managers)

---

### 🔧 Backend Setup (FastAPI)

**1. Clone the repository**
```bash
git clone https://github.com/your-username/thrive-ai.git
cd thrive-ai
```

**2. Navigate to the backend directory**
```bash
cd backend
```

**3. Create and activate a virtual environment**
```bash
python -m venv venv

# Windows
venv\Scripts\activate

# macOS / Linux
source venv/bin/activate
```

**4. Install dependencies**
```bash
pip install -r requirements.txt
```

**5. Configure environment variables**

Create a `.env` file in the `backend/` directory:
```env
MONGO_URI=your_mongodb_atlas_connection_string
DB_NAME=thriveai
SECRET_KEY=your_secret_key
```

**6. Run the backend server**
```bash
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

The API will be live at `http://localhost:8000` 🎉
API docs available at `http://localhost:8000/docs`

---

### 📱 Flutter App Setup

**1. Navigate to the Flutter app directory**
```bash
cd ../mobile
```

**2. Install Flutter dependencies**
```bash
flutter pub get
```

**3. Configure the API base URL**

In `lib/core/constants/api_constants.dart`, update:
```dart
const String baseUrl = 'http://localhost:8000'; // or your deployed URL
```

**4. Run the app**
```bash
flutter run
```

> 💡 Make sure an emulator is running or a physical device is connected.
