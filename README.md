# 🌿 Thrive AI

**Your Intelligent Mental Wellness Companion**

![Python](https://img.shields.io/badge/Python-3.10+-3776AB?style=flat-square&logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-async-009688?style=flat-square&logo=fastapi&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-8.0+-4479A1?style=flat-square&logo=mysql&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-62%20passing-brightgreen?style=flat-square)

> **Thrive AI** fuses physiological signals from wearable sensors with a conversational AI assistant to help users understand, track, and improve their emotional wellbeing — in real time.

---

## 🧠 About

Mental health monitoring has historically been reactive — you seek help *after* a crisis. **Thrive AI** flips this model.

A trained **Random Forest** stress classifier turns heart-rate and skin-conductance features into a live stress estimate, a hardened **FastAPI** backend serves it securely, and a polished **Flutter** app surfaces it as dashboards, vitals, insights, and an empathetic chat assistant with a built-in crisis safety guardrail. Everything the app shows is **real model output** — never canned data.

---

## ✨ Features

- 📊 **Real-time stress monitoring** — physiological readings scored by the ML model, with wellness score, mood tags, and 7-day trend charts.
- 🤖 **Conversational AI assistant** — context-aware chat grounded in your current stress state (Anthropic LLM with a local CBT fallback, so it always answers).
- 🛟 **Crisis safety guardrail** — every message is screened (leetspeak-proof normalization) before the LLM; crisis language gets an immediate referral response and an encrypted audit trail.
- 📱 **Mobile-first experience** — sessions, vitals, analytics, notifications derived from live data, guided breathing, and a clearly-labelled simulated sensor stream (WESAD replay) for demos.
- 🔐 **Security by default** — JWT + rotating refresh tokens, bcrypt, Fernet-encrypted chat at rest, rate limiting, security headers, and strict startup-safety checks.

---

## 🛠️ Tech Stack

| Layer | Technology |
| --- | --- |
| 🧠 ML | Scikit-learn Random Forest · LOSO cross-validation · joblib |
| 🚀 Backend | FastAPI (async) · SQLAlchemy 2.x · Alembic migrations |
| 🛢️ Database | MySQL 8.0+ (async via `aiomysql`) |
| ⚡ Cache | Redis (optional — degrades to an in-process TTL cache) |
| 🤖 LLM | Anthropic API (optional — local CBT script fallback) |
| 📱 App | Flutter · Dio · `flutter_secure_storage` · Google Sign-In |
| 🛡️ Hardening | `slowapi` rate limiting · Fernet encryption at rest · security headers |

---

## 🚀 Quick Start

### ✅ Prerequisites

| Tool | Version |
| --- | --- |
| 🐍 Python | 3.10+ |
| 📱 Flutter SDK | 3.x (stable) |
| 🛢️ MySQL | 8.0+ |
| ⚡ Redis | optional (the app runs fine without it) |

### 1️⃣ Clone the repository

```bash
git clone https://github.com/AsjalAbdullahButt/Thrive-AI.git
cd Thrive-AI
```

### 2️⃣ Set up the backend

**a. Create a virtual environment and install dependencies**

```bash
cd backend
python -m venv .venv

# Windows
.venv\Scripts\activate
# macOS / Linux
source .venv/bin/activate

pip install -r requirements.txt
```

**b. Create the MySQL database**

```sql
CREATE DATABASE thrive_ai CHARACTER SET utf8mb4;
CREATE USER 'thrive_user'@'localhost' IDENTIFIED BY 'your_password';
GRANT ALL PRIVILEGES ON thrive_ai.* TO 'thrive_user'@'localhost';
```

**c. Configure the environment**

```bash
# still inside backend/
cp .env.example .env
```

Open `.env` and set:

- `DATABASE_URL` — your MySQL credentials (URL-encode special characters, e.g. `@` → `%40`).
- `JWT_SECRET` — generate one:

  ```bash
  python -c "import secrets; print(secrets.token_hex(32))"
  ```

- `CHAT_ENCRYPTION_KEY` *(recommended)* — generate one:

  ```bash
  python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
  ```

Everything else (Redis, Anthropic key, admin key) is **optional** — the app degrades gracefully without them.

**d. Create the schema and start the server**

```bash
python scripts/init_db.py        # quick dev path (idempotent)
# or, the versioned-migrations path:
alembic upgrade head

uvicorn app.main:app --host 0.0.0.0 --port 8000
```

**e. Verify it's up** 🩺

```bash
curl http://localhost:8000/health
# → {"status":"ok","database":"ok","cache":{...},"model":{"ok":true,...}}
```

> 🧠 The backend loads the trained model bundle from `ml/models/model.joblib` (path configurable via `MODEL_PATH`). If you need to retrain it, see [Retraining the model](#-retraining-the-model-optional).

### 3️⃣ Enable Google Sign-In (one-time)

1. In [Google Cloud Console](https://console.cloud.google.com/) → **APIs & Services → Credentials**, create an **OAuth client ID → Web application** and copy its Client ID.
2. Create a second **OAuth client ID → Android** with:
   - Package name: **`com.thriveai.app`**
   - SHA-1 from your keystore: `cd "Thrive AI/android" && ./gradlew signingReport` (use the *debug* variant SHA-1 for development, the *release* one for signed builds).
3. Put the **Web** client ID in `backend/.env` as `GOOGLE_WEB_CLIENT_ID` — the same value is passed to the app in the next step.

### 4️⃣ Run the Flutter app

```bash
cd "Thrive AI"
flutter pub get
flutter run \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000 \
  --dart-define=GOOGLE_WEB_CLIENT_ID=1234567890-abcdef.apps.googleusercontent.com
```

- 🌐 `API_BASE_URL` — `10.0.2.2` reaches your machine from the Android emulator; use your LAN IP for a physical device.
- 🔑 `GOOGLE_WEB_CLIENT_ID` — the **Web** OAuth client ID from step 3.
- 📦 Release builds sign automatically from `android/key.properties` (see `android/key.properties.example`).

### 5️⃣ Verify end-to-end (optional but satisfying ✅)

With the backend running:

```bash
cd backend
python scripts/smoke.py
# → 16/16 checks: register → login → token refresh → reading → dashboard → chat → logout
```

---

## ⚡ App Performance

Engineered so the app feels instant and stays cheap to run:

- 🔁 **Request de-duplication + TTL caching** — identical concurrent GETs share one network call, and hot endpoints (`/dashboard`, sessions, vitals, profile) are served from a 20-second client cache that is invalidated the moment you submit new data. Duplicate dashboard fetches: eliminated.
- 🗜️ **GZip compression** — responses over 1 KB are compressed server-side.
- 🔄 **Silent token refresh** — expired access tokens are renewed in the background with rotating 30-day refresh tokens; users are never bounced to the login screen mid-task (a shared in-flight future prevents refresh stampedes).
- 📶 **Resilient networking** — idempotent GETs retry with exponential backoff, an offline banner appears when connectivity drops, and a local JWT-expiry pre-check avoids doomed round-trips.
- ⚙️ **Fully async backend** — FastAPI + async SQLAlchemy + optional Redis; per-route rate limits (login 5/min, chat 20/min, estimate 60/min …) and a 1 MB body cap keep it stable under abuse.
- 🧪 **Proven by tests** — **41** Flutter tests (rendering, live-data states, replay stream, cache/dedupe), **21** backend tests (auth, rotation, rate limits, encryption, guardrail, ownership), and a **16-check** end-to-end smoke script — all green.

---

## 📊 Model Performance

Evaluated with **Leave-One-Subject-Out (LOSO) cross-validation** — the model is always tested on a person it has never seen, the honest setting for physiological ML:

| Metric | Score |
| --- | --- |
| 🎯 Mean Accuracy | **64.9% ± 14.2%** |
| ⚖️ Mean Macro F1 | **58.7% ± 17.7%** |
| 🏆 Best subjects | S16 (91.6%) · S9 (84.0%) · S15 (82.7%) |

**Top predictive features:**

1. 🖐️ `mean_scl` — skin conductance level (**30.7%**)
2. ❤️ `mean_hr` — heart rate (**17.4%**)
3. 📈 `hf_power` — HRV high-frequency power (**11.6%**)
4. 📉 `sdnn` — RR-interval standard deviation (**10.7%**)

The deployed bundle (`ml/models/model.joblib`) is self-describing — model, scaler, and feature contract travel together, and the backend exposes the contract at `GET /physiological/feature-contract` so client and model can never drift apart.

---

## 🧬 Dataset: WESAD

The model is trained on **WESAD (Wearable Stress and Affect Detection)** — the standard public benchmark for wearable stress research, collected with chest- and wrist-worn sensors (ECG, EDA, respiration, temperature) under controlled baseline / stress / amusement conditions.

- 📥 **Where to get it:** freely available from the [official WESAD page (University of Siegen)](https://ubicomp.eti.uni-siegen.de/home/datasets/icmi18/).
- 📊 **What we use:** 2,895 windowed samples · 15 subjects · 10 physiological features · 3 affect labels (baseline / stress / amusement).

> 📖 **Citation:** Schmidt, P., Reiss, A., Dürichen, R., Marberger, C., & Van Laerhoven, K. (2018). *Introducing WESAD, a Multimodal Dataset for Wearable Stress and Affect Detection.* ICMI 2018. [doi:10.1145/3242969.3242985](https://doi.org/10.1145/3242969.3242985)

---

## 🔁 Retraining the model (optional)

The trained bundle ships with the project — retraining is only needed if you change features or data. Place the WESAD feature CSV at `data/raw/wesad_raw/WESAD.csv`, then:

```bash
python ml/train.py
```

This cleans the data, runs LOSO cross-validation across all 15 subjects, trains the final Random Forest, and writes the artifacts, evaluation plots (confusion matrix, feature importance, per-subject accuracy), and a full report to `ml/`.

---

## 🔐 Security Highlights

- 🔑 JWT access tokens + **rotating refresh tokens** (single-use, server-side revocation via `jti` denylist).
- 🧂 Passwords stored as salted **bcrypt** hashes; password reset via single-use OTP with enumeration-safe responses.
- 🔒 Chat messages and crisis-audit excerpts are **Fernet-encrypted at rest**.
- 🛡️ Security headers on every response (HSTS in prod), `Cache-Control: no-store` on auth, Android cleartext traffic blocked in release builds.
- 🚦 Startup-safety validators: the server **refuses to boot** with a weak `JWT_SECRET` or unsafe production config.
- 🤖 CI (GitHub Actions) runs the full backend + Flutter test suites, dependency audits (`pip-audit`), and a gitleaks secrets scan on every push.

---

Made with 💚 to make mental wellness proactive, not reactive.
