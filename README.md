# 🌿 Thrive AI

**Wearable stress signals + a conversational AI assistant, in one mental wellness app.**

![Python](https://img.shields.io/badge/Python-3.10+-3776AB?style=flat-square&logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-async-009688?style=flat-square&logo=fastapi&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-8.0+-4479A1?style=flat-square&logo=mysql&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-87%20backend%20%2B%2075%20Flutter-brightgreen?style=flat-square)
![Coverage](https://img.shields.io/badge/Backend%20coverage-%E2%89%A589%25-brightgreen?style=flat-square)

---

## 🧠 What it does

- Reads physiological signals (heart rate, HRV, skin conductance) from a wearable
- Scores them with a trained ML model into a live **stress estimate**
- Shows it as a dashboard: wellness score, vitals, 7-day trends, insights
- Adds an **AI chat assistant** grounded in your current stress state
- Screens every chat message for crisis language **before** it reaches the LLM

Everything the app shows is real model output — nothing is hardcoded or canned.

---

## 🏗️ Architecture

```mermaid
flowchart LR
    App["📱 Flutter App"] -- HTTPS / JSON --> API["🚀 FastAPI Backend"]
    API --> DB[("🛢️ MySQL\nusers · sessions · chat")]
    API --> Cache[("⚡ Redis\nrate limits · token denylist")]
    API --> ML["🧠 ML Model\nRandomForest (joblib)"]
    API --> LLM["🤖 Groq LLM\n(local CBT fallback)"]
```

- **Flutter app** — the only thing the user touches. Talks to the backend over HTTPS, never to MySQL/Redis/the model directly.
- **FastAPI backend** — one async service. Auth, rate limiting, encryption, and routing all live here.
- **MySQL** — durable storage: users, sessions, physiological readings, chat history.
- **Redis** — rate-limit counters and the refresh-token denylist. Optional in dev, required in prod (without it, that state isn't durable across restarts).
- **ML model** — a self-describing `joblib` bundle (model + scaler + feature contract + label map travel together). The backend never hardcodes feature order or labels.
- **Groq LLM** — powers chat replies; falls back to a local CBT script if the API key is missing or the call fails, so chat never goes silent.

---

## 🛠️ Tech stack

| Layer | Technology |
| --- | --- |
| 🧠 ML | Scikit-learn Random Forest · LOSO cross-validation · joblib |
| 🚀 Backend | FastAPI (async) · SQLAlchemy 2.x · Alembic migrations |
| 🛢️ Database | MySQL 8.0+ (async via `aiomysql`) |
| ⚡ Cache | Redis (optional in dev, **required in prod**) |
| 🤖 LLM | Groq API (optional — local CBT fallback) |
| 📱 App | Flutter · Dio · `flutter_secure_storage` · Google Sign-In |
| 🛡️ Hardening | `slowapi` rate limiting · Fernet encryption at rest · security headers |

---

## ✨ Features

- 📊 **Live stress monitoring** — wellness score, mood tags, 7-day trend charts
- 🤖 **AI chat** — multi-turn, context-aware, always answers (LLM or CBT fallback)
- 🛟 **Crisis safety guardrail** — leetspeak-proof screening, immediate referral response, encrypted audit trail
- 📱 **Mobile-first** — sessions, vitals, analytics, notifications, guided breathing, and a clearly-labelled simulated sensor demo (WESAD replay)
- 🔐 **Secure by default** — JWT + rotating refresh tokens, bcrypt, Fernet-encrypted chat, rate limiting, security headers

---

## 🚀 Quick setup

### Prerequisites

| Tool | Version |
| --- | --- |
| 🐍 Python | 3.10+ |
| 📱 Flutter SDK | 3.x (stable) |
| 🛢️ MySQL | 8.0+ |
| ⚡ Redis | optional in dev, required in prod |
| 🐳 Docker | optional — see [one-command Docker path](#-or-run-it-all-with-docker) |

### 1. Clone

```bash
git clone https://github.com/AsjalAbdullahButt/Thrive-AI.git
cd Thrive-AI
```

### 2. Backend

```bash
cd backend
python -m venv .venv

# Windows
.venv\Scripts\activate
# macOS / Linux
source .venv/bin/activate

pip install -r requirements.txt
```

Create the database:

```sql
CREATE DATABASE thrive_ai CHARACTER SET utf8mb4;
CREATE USER 'thrive_user'@'localhost' IDENTIFIED BY 'your_password';
GRANT ALL PRIVILEGES ON thrive_ai.* TO 'thrive_user'@'localhost';
```

Configure `.env`:

```bash
cp .env.example .env
```

Set in `.env`:

- `DATABASE_URL` — your MySQL credentials (URL-encode special chars, e.g. `@` → `%40`)
- `JWT_SECRET` — generate with `python -c "import secrets; print(secrets.token_hex(32))"`
- `CHAT_ENCRYPTION_KEY` *(recommended)* — generate with `python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`

Everything else (Redis, Groq key, admin key) is optional — the app degrades gracefully without it.

Create the schema and start the server:

```bash
python scripts/init_db.py        # quick dev path (idempotent)
# or the versioned-migrations path:
alembic upgrade head

uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Verify:

```bash
curl http://localhost:8000/health
# → {"status":"ok","database":"ok","cache":{...},"model":{"ok":true,...}}
```

> The backend loads the trained model from `ml/models/model.joblib` (`MODEL_PATH` to override). Retraining steps: [below](#-retraining-the-model-optional).

### 3. Google Sign-In (one-time)

1. [Google Cloud Console](https://console.cloud.google.com/) → **APIs & Services → Credentials** → create an **OAuth client ID → Web application**, copy its Client ID.
2. Create a second **OAuth client ID → Android**:
   - Package name: `com.thriveai.app`
   - SHA-1: `cd "Thrive AI/android" && ./gradlew signingReport` (debug SHA-1 for dev, release SHA-1 for signed builds)
3. Put the **Web** client ID in `backend/.env` as `GOOGLE_WEB_CLIENT_ID` — you'll pass the same value to the app next.

### 4. Flutter app

```bash
cd "Thrive AI"
flutter pub get
flutter run \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000 \
  --dart-define=GOOGLE_WEB_CLIENT_ID=1234567890-abcdef.apps.googleusercontent.com
```

- `API_BASE_URL` — `10.0.2.2` reaches your machine from the Android emulator; use your LAN IP for a physical device
- `GOOGLE_WEB_CLIENT_ID` — the **Web** OAuth client ID from step 3
- Release builds sign automatically from `android/key.properties` (see `android/key.properties.example`)

### 5. Verify end-to-end (optional)

```bash
cd backend
python scripts/smoke.py
# → 16/16 checks: register → login → token refresh → reading → dashboard → chat → logout
```

---

## 🐳 Or run it all with Docker

One stack: backend + MySQL + Redis, migrations applied on startup.

```bash
cp backend/.env.example .env      # set JWT_SECRET, CHAT_ENCRYPTION_KEY, MYSQL_* passwords
docker compose up --build
curl http://localhost:8000/health
```

- Multi-stage, slim, non-root backend image; container `HEALTHCHECK` hits `/ready`
- Migrations run automatically before the app serves traffic
- Runs with `ENV=prod` semantics against a real Redis
- Point Flutter at it with `--dart-define=API_BASE_URL=http://10.0.2.2:8000`

### Environment variables

Full list in [`backend/.env.example`](backend/.env.example). The essentials:

| Var | Required | Purpose |
| --- | --- | --- |
| `ENV` | – | `dev` (default) or `prod` (strict validators) |
| `DATABASE_URL` | ✅ | MySQL async DSN (`mysql+aiomysql://…`) |
| `REDIS_URL` | prod | Durable denylist + rate-limit storage |
| `JWT_SECRET` | ✅ | ≥32-char signing secret |
| `CHAT_ENCRYPTION_KEY` | prod | Fernet key for chat-at-rest |
| `GOOGLE_WEB_CLIENT_ID` | – | Web OAuth client id for Google Sign-In |
| `GROQ_API_KEY` | – | LLM provider (falls back to local CBT scripts) |
| `ADMIN_API_KEY` | – | Guards `GET /admin/safety-events` (404 when unset) |
| `SENTRY_DSN` | – | Optional error tracking (no-op when unset) |
| `PER_USER_CALIBRATION` | – | Per-user z-score calibration (off by default) |

---

## ⚡ Performance

- 🔁 Request de-duplication + 20s TTL cache on hot endpoints (dashboard, sessions, vitals, profile) — invalidated the moment you submit new data
- 🗜️ GZip compression for responses over 1 KB
- 🔄 Silent token refresh — expired tokens renew in the background, no forced re-login; a shared in-flight future prevents refresh stampedes
- 📶 Resilient networking — idempotent GETs retry with backoff, offline banner on disconnect, local JWT pre-check avoids doomed requests
- ⚙️ Fully async backend with per-route rate limits (login 5/min, chat 20/min, estimate 60/min) and a 1 MB body cap

---

## 📊 Model performance

Evaluated with **Leave-One-Subject-Out (LOSO)** cross-validation — always tested on a person it's never seen. Numbers are read straight from the deployed bundle (also at `GET /health`) and reproduced by `python ml/train.py`.

| Metric (LOSO, 3-class) | Score |
| --- | --- |
| 🎯 Accuracy — personalized (per-user z-scoring) | **68.3%** |
| 🧊 Accuracy — cold-start (new user) | **62.5%** |
| ⚖️ Macro-F1 — personalized | **61.6%** |
| 📏 Majority-class baseline | 52.8% |

> Binary stress-vs-rest accuracy is 75.1%/72.3%, but that's near the 83% majority baseline — judge by macro-F1/recall, not raw accuracy. `StratifiedKFold` window-level numbers (81–84%) leak within-subject windows across folds and are optimistic; shown for context only.

**Top predictive features:**

1. 🖐️ `mean_scl` — skin conductance level (32.2%)
2. 💧 `mean_scr_amplitude` — mean SCR amplitude (13.9%)
3. 📶 `scr_peak_count` — SCR peak count (13.1%)
4. 📉 `sdnn` — RR-interval standard deviation (12.0%)

The bundle (`ml/models/model.joblib`) is self-describing: model, scaler, the 8-feature contract, and the label map (`{0: baseline, 1: stress, 2: amusement}`) travel together. A **contract test** (`backend/tests/test_model_contract.py`) fails CI if `train.py` and the artifact ever drift apart.

---

## 🧬 Dataset: WESAD

- **What:** WESAD (Wearable Stress and Affect Detection) — the standard public benchmark for wearable stress research (chest + wrist sensors: ECG, EDA, respiration, temperature)
- **Get it:** [official WESAD page, University of Siegen](https://ubicomp.eti.uni-siegen.de/home/datasets/icmi18/)
- **What's deployed:** 965 windowed samples · 13 subjects (S4–S11, S13–S17) · 8 features · 3 labels (baseline=510 / stress=161 / amusement=294)
- **Features:** `mean_hr, rmssd, sdnn, pnn50, hf_power, mean_scl, scr_peak_count, mean_scr_amplitude`

> **Citation:** Schmidt, P., Reiss, A., Dürichen, R., Marberger, C., & Van Laerhoven, K. (2018). *Introducing WESAD, a Multimodal Dataset for Wearable Stress and Affect Detection.* ICMI 2018. [doi:10.1145/3242969.3242985](https://doi.org/10.1145/3242969.3242985)

---

## 🔁 Retraining the model (optional)

The trained bundle ships with the project — retraining is only needed if you change features or data.

```bash
# Reproduce the deployed bundle to a temp path (doesn't overwrite the shipped one):
python ml/train.py --out /tmp/model.joblib --no-plots
# Or retrain in place:
python ml/train.py
```

`train.py` per-subject z-scores the 8 features, runs LOSO + StratifiedKFold + cold-start evaluation, trains the final `RandomForest(n_estimators=200, max_depth=10, min_samples_leaf=2, class_weight='balanced')`, and reproduces the shipped `model.joblib` bit-for-bit on the same data. Its output must pass `backend/tests/test_model_contract.py` — the feature set, label map, and estimator shape are the single source of truth, checked so the backend can never drift from what was trained.

---

## 🔐 Security highlights

- 🔑 Rotating refresh tokens with **reuse detection** — replaying an already-rotated token revokes the whole token family
- 🧂 Bcrypt password hashes; single-use OTP password reset with enumeration-safe responses
- 🔒 Chat messages + crisis-audit excerpts Fernet-encrypted at rest
- 🛡️ Security headers on every response (HSTS in prod), `Cache-Control: no-store` on auth, Android cleartext blocked in release
- 🚦 Startup refuses to boot on a weak `JWT_SECRET`, unsafe prod CORS, missing prod encryption key, or unreachable Redis in prod
- 🤖 CI enforces coverage gate, `ruff` + `mypy`, `pip-audit` (0 known vulnerabilities), and a gitleaks secrets scan

---

## 🧪 Running tests & checks

```bash
# Backend (from backend/, venv active)
pip install -r requirements-dev.txt
python -m pytest -q --cov=app --cov-fail-under=70
ruff check app tests
ruff format --check app
mypy app/services app/security.py

# Flutter (from "Thrive AI/")
flutter analyze --fatal-infos
flutter test

# Optional load smoke test (needs k6 + a running backend + a token)
k6 run -e BASE_URL=http://localhost:8000 -e TOKEN=$TOKEN backend/scripts/load_smoke.js
```

CI runs all of the above on every push. Model-contract, calibration, and integration tests use the shipped `ml/models/model.joblib`.

---

## 📈 Observability

- **Logs** — JSON in prod, human-readable in dev; each request logs `request_id`, method, path, status, latency, `user_id`. Bodies, tokens, and chat content are never logged.
- **Metrics** — `GET /metrics` (Prometheus format): requests by status, crisis events, LLM vs CBT-fallback calls, cache hit/miss.
- **Health** — `GET /health` (DB + cache + model status) and `GET /ready` (503 until model loads).
- **Errors** — set `SENTRY_DSN` to enable Sentry; no-op when unset.

---

## ⚠️ Known limitations

- Model accuracy is modest and dataset-bound — ~68% personalized / ~63% cold-start LOSO accuracy on 13 WESAD subjects. A directional wellness signal, **not a medical diagnosis** (the UI says so).
- The model's signature is HRV-driven: low HRV → stress, high skin-conductance arousal → amusement (WESAD's amusement condition is also high-arousal — counter-intuitive but faithful to the data).
- Per-user calibration is off by default; when on, its rolling baseline lives in cache (durable only with Redis).
- Some UI surfaces are sample data, not live — sleep card, per-vital history charts, monthly/quarterly analytics — each visibly badged "Demo". HR/HRV, 7-day mood/stress trend, wellness score, mood tag, and AI insight text are live.
- Raw-signal ingestion isn't implemented — the app sends a pre-computed 8-feature vector.
- `docker compose up` wasn't runtime-verified in this environment (no Docker available here); compose/Dockerfile are syntactically valid, entrypoint is standard.

---

## 📓 Runbook

- **Rotate a secret:** generate a new value (commands in `.env.example`), update the secret store, roll the backend. Rotating `JWT_SECRET` logs everyone out. Rotating `CHAT_ENCRYPTION_KEY` makes old chat rows undecryptable — keep the old key or plan a re-encryption migration.
- **Logs & metrics:** filter logs by `request_id` or `user_id`; scrape `GET /metrics`. Watch `thrive_crisis_events_total` and `thrive_llm_calls_total{result="fallback"}`.
- **Crisis events:** written encrypted in the same transaction as the flagged chat turn. Set `ADMIN_API_KEY`, read `GET /admin/safety-events` with header `X-Admin-Api-Key` (404 until the key is set).
- **Roll back a migration:** `cd backend && alembic downgrade -1` (or a specific revision). Docker runs `alembic upgrade head` on boot — to roll back, exec into the container or run alembic against `DATABASE_URL` directly.
- **Verify durable state (prod):** with Redis up, mint a token, restart the worker, confirm a revoked/rotated token stays rejected.
- **TLS:** terminate at your reverse proxy/load balancer — the app assumes HTTPS in prod (emits HSTS) but doesn't terminate TLS itself.

---

## 🔎 API docs

Interactive OpenAPI docs at **`/docs`** (Swagger UI) and **`/redoc`**. Routes are tagged (`auth`, `chat`, `dashboard`, `physiological`, `sessions`, `admin`, `meta`) with response models.
