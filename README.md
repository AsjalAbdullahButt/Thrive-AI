# 🌿 Thrive AI

**Your Intelligent Mental Wellness Companion**

![Python](https://img.shields.io/badge/Python-3.10+-3776AB?style=flat-square&logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-async-009688?style=flat-square&logo=fastapi&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-8.0+-4479A1?style=flat-square&logo=mysql&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-52%20backend%20%2B%2043%20Flutter-brightgreen?style=flat-square)
![Coverage](https://img.shields.io/badge/Backend%20coverage-%E2%89%A578%25-brightgreen?style=flat-square)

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
| ⚡ Cache | Redis (optional in dev, **required in prod** — see below) |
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
| ⚡ Redis | optional in dev; **required in prod** (durable token denylist + rate limits) |
| 🐳 Docker | optional (a one-command `docker compose` stack is provided) |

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

## 🐳 Run the whole stack with Docker (fastest path)

A `docker compose` stack wires the backend + MySQL + Redis together, applies
Alembic migrations on startup, and serves on `:8000` — no local Python/MySQL setup.

```bash
cp backend/.env.example .env      # then set JWT_SECRET, CHAT_ENCRYPTION_KEY, MYSQL_* passwords
docker compose up --build
curl http://localhost:8000/health # → {"status":"ok",...}
```

- The backend image is multi-stage (slim, non-root) and copies the read-only
  model bundle from `ml/models/`. Its container `HEALTHCHECK` hits `/ready`.
- Migrations run automatically via the entrypoint before the app serves traffic.
- Under compose the backend runs with `ENV=prod` semantics against a real Redis,
  so the durable-state startup checks are exercised.
- Point the Flutter app at it with `--dart-define=API_BASE_URL=http://10.0.2.2:8000`.

### 🔑 Environment variables

Every variable is documented in [`backend/.env.example`](backend/.env.example).
The essentials:

| Var | Required | Purpose |
| --- | --- | --- |
| `ENV` | – | `dev` (default) or `prod` (strict validators) |
| `DATABASE_URL` | ✅ | MySQL async DSN (`mysql+aiomysql://…`) |
| `REDIS_URL` | prod | Durable denylist + rate-limit storage |
| `JWT_SECRET` | ✅ | ≥32-char signing secret |
| `CHAT_ENCRYPTION_KEY` | prod | Fernet key for chat-at-rest |
| `GOOGLE_WEB_CLIENT_ID` | – | Web OAuth client id for Google Sign-In |
| `ANTHROPIC_API_KEY` | – | LLM provider (falls back to local CBT scripts) |
| `ADMIN_API_KEY` | – | Guards `GET /admin/safety-events` (404 when unset) |
| `SENTRY_DSN` | – | Optional error tracking (no-op when unset) |
| `PER_USER_CALIBRATION` | – | Enable per-user z-score calibration (off by default) |

---

## ⚡ App Performance

Engineered so the app feels instant and stays cheap to run:

- 🔁 **Request de-duplication + TTL caching** — identical concurrent GETs share one network call, and hot endpoints (`/dashboard`, sessions, vitals, profile) are served from a 20-second client cache that is invalidated the moment you submit new data. Duplicate dashboard fetches: eliminated.
- 🗜️ **GZip compression** — responses over 1 KB are compressed server-side.
- 🔄 **Silent token refresh** — expired access tokens are renewed in the background with rotating 30-day refresh tokens; users are never bounced to the login screen mid-task (a shared in-flight future prevents refresh stampedes).
- 📶 **Resilient networking** — idempotent GETs retry with exponential backoff, an offline banner appears when connectivity drops, and a local JWT-expiry pre-check avoids doomed round-trips.
- ⚙️ **Fully async backend** — FastAPI + async SQLAlchemy + optional Redis; per-route rate limits (login 5/min, chat 20/min, estimate 60/min …) and a 1 MB body cap keep it stable under abuse.
- 🧪 **Proven by tests** — **43** Flutter tests (rendering, live-data states, demo-badge honesty, silent token-refresh/replay, replay stream, cache/dedupe) and **52** backend tests (auth + refresh rotation & **reuse detection**, rate limits, encryption, guardrail, ownership, model contract, calibration, durable-state, observability, integration), with a CI **coverage gate ≥ 70%** (currently ~78%) — all green.

---

## 📊 Model Performance

Evaluated with **Leave-One-Subject-Out (LOSO) cross-validation** — the model is always tested on a person it has never seen, the honest setting for physiological ML. These numbers are read straight from the deployed bundle (also surfaced at `GET /health`) and reproduced exactly by `python ml/train.py`:

| Metric (LOSO, 3-class) | Score |
| --- | --- |
| 🎯 Accuracy — personalized (per-user z-scoring) | **68.3%** |
| 🧊 Accuracy — cold-start (new user, no baseline) | **62.5%** |
| ⚖️ Macro-F1 — personalized | **61.6%** |
| 📏 Majority-class baseline | 52.8% |

> Binary **stress-vs-rest** LOSO accuracy is 75.1% (personalized) / 72.3% (cold-start), but that's near the 83% majority baseline — judge it by macro-F1 and stress recall, not raw accuracy. The `StratifiedKFold` window-level numbers (81–84%) are **optimistic** (they leak within-subject windows across folds) and are reported only for context.

**Top predictive features** (from the bundle's `feature_importance`):

1. 🖐️ `mean_scl` — skin conductance level (**32.2%**)
2. 💧 `mean_scr_amplitude` — mean SCR amplitude (**13.9%**)
3. 📶 `scr_peak_count` — SCR peak count (**13.1%**)
4. 📉 `sdnn` — RR-interval standard deviation (**12.0%**)

The deployed bundle (`ml/models/model.joblib`) is **self-describing** — model, scaler, the 8-feature contract, the label map (`{0: baseline, 1: stress, 2: amusement}`), and all evaluation metrics travel together. The backend never hardcodes labels or feature order: it reads them from the artifact, exposes the contract at `GET /physiological/feature-contract`, and a **contract test** (`backend/tests/test_model_contract.py`) fails CI if `train.py` or the artifact ever drift apart.

---

## 🧬 Dataset: WESAD

The model is trained on **WESAD (Wearable Stress and Affect Detection)** — the standard public benchmark for wearable stress research, collected with chest- and wrist-worn sensors (ECG, EDA, respiration, temperature) under controlled baseline / stress / amusement conditions.

- 📥 **Where to get it:** freely available from the [official WESAD page (University of Siegen)](https://ubicomp.eti.uni-siegen.de/home/datasets/icmi18/).
- 📊 **What the deployed model uses:** 965 windowed samples · 13 subjects (S4–S11, S13–S17) · **8** physiological features · 3 affect labels (baseline=510 / stress=161 / amusement=294). Features: `mean_hr, rmssd, sdnn, pnn50, hf_power, mean_scl, scr_peak_count, mean_scr_amplitude`.

> 📖 **Citation:** Schmidt, P., Reiss, A., Dürichen, R., Marberger, C., & Van Laerhoven, K. (2018). *Introducing WESAD, a Multimodal Dataset for Wearable Stress and Affect Detection.* ICMI 2018. [doi:10.1145/3242969.3242985](https://doi.org/10.1145/3242969.3242985)

---

## 🔁 Retraining the model (optional)

The trained bundle ships with the project — retraining is only needed if you change features or data. The windowed dataset lives at `data/raw/wesad_raw/WESAD_clean.csv`. Then:

```bash
# Reproduce the deployed bundle to a temp path (does NOT overwrite the shipped one):
python ml/train.py --out /tmp/model.joblib --no-plots
# Or retrain in place:
python ml/train.py
```

`train.py` per-subject z-scores the 8 features, runs LOSO + StratifiedKFold + cold-start evaluation, trains the final `RandomForest(n_estimators=200, max_depth=10, min_samples_leaf=2, class_weight='balanced')`, and writes the self-describing bundle + report to `ml/`. It reproduces the shipped `model.joblib` **bit-for-bit** on the same data, and its output must pass `backend/tests/test_model_contract.py`.

> **The artifact contract:** the feature set (8, ordered), the label map, and the estimator's shape are the single source of truth. `train.py`, `ml_service`, and `config.STRESS_STATE_MAP` are all validated against the artifact by the contract test — nothing hardcodes labels or features. This is what prevents the train/serve drift that a stress-detection model is most likely to ship with.

---

## 🔐 Security Highlights

- 🔑 JWT access tokens + **rotating refresh tokens** with **reuse detection**: rotation is single-use, and replaying an already-rotated token revokes the entire token *family* (theft response) via a per-user generation counter.
- 🧂 Passwords stored as salted **bcrypt** hashes; password reset via single-use OTP with enumeration-safe responses.
- 🔒 Chat messages and crisis-audit excerpts are **Fernet-encrypted at rest**.
- 🛡️ Security headers on every response (HSTS in prod), `Cache-Control: no-store` on auth, Android cleartext traffic blocked in release builds; request bodies bounded (1 MB middleware + per-field schema caps).
- 🚦 Startup-safety validators: the server **refuses to boot** with a weak `JWT_SECRET`, unsafe production CORS, a missing prod encryption key, or — in prod — an **unreachable Redis** (which would make the token denylist and rate limits non-durable).
- 🤖 CI (GitHub Actions) runs backend + Flutter test suites with a coverage gate, `ruff` + `mypy` lint, an **enforcing** `pip-audit` (currently 0 known vulnerabilities), and a gitleaks secrets scan that fails the build.

---

## 🧪 Running the tests & checks

```bash
# Backend (from backend/, venv active)
pip install -r requirements-dev.txt              # adds ruff + mypy
python -m pytest -q --cov=app --cov-fail-under=70 # tests + coverage gate
ruff check app tests                              # lint
ruff format --check app                           # format
mypy app/services app/security.py                 # types on the security-critical surface

# Flutter (from "Thrive AI/")
flutter analyze --fatal-infos
flutter test

# Optional load smoke test (needs k6 + a running backend + a token)
k6 run -e BASE_URL=http://localhost:8000 -e TOKEN=$TOKEN backend/scripts/load_smoke.js
```

CI runs all of the above on every push; the model-contract, calibration, and integration tests use the shipped `ml/models/model.joblib`.

---

## 📈 Observability

- **Structured logging** — JSON lines in prod (`ENV=prod`), human-readable in dev. Each request logs `request_id`, method, path, status, latency, and `user_id` when authenticated. Request/response bodies, tokens, and chat content are **never** logged (enforced by an allow-list + a test).
- **Metrics** — `GET /metrics` exposes Prometheus-format counters: HTTP requests by status class, crisis events, LLM provider-calls vs CBT fallbacks, and cache hit/miss. No external dependency.
- **Health** — `GET /health` (DB + cache + model status, with real LOSO/cold-start metrics) and `GET /ready` (503 until the model is loaded; used by the container healthcheck).
- **Error tracking** — set `SENTRY_DSN` to enable Sentry; it's a no-op when unset or the SDK isn't installed.

---

## ⚠️ Known limitations (stated honestly)

- **Model accuracy is modest and dataset-bound.** LOSO 3-class accuracy is ~68% personalized / ~63% cold-start on WESAD's 13 subjects — a *directional* wellness signal, **not** a medical diagnosis (the UI says so near the readout). Binary stress accuracy sits near the majority baseline; trust macro-F1/recall.
- **The model's learned signature is HRV-driven.** Low HRV → stress; high skin-conductance arousal maps to *amusement* (WESAD's amusement condition is also high-arousal), which is counter-intuitive but faithful to the data.
- **Per-user calibration is off by default** and, when on, keeps its rolling baseline in the cache (durable only with Redis). It's a hook, not yet a fully personalized model.
- **Some UI surfaces are demo/sample data**, not live: the sleep card, per-vital history charts, and monthly/quarterly analytics have no backend source yet — each is **visibly badged “Demo”** so it can't be mistaken for real data. HR/HRV current values, the 7-day mood/stress trend, wellness score, mood tag, and the AI insight text are live.
- **Raw-signal ingestion isn't implemented** — the app sends a pre-computed 8-feature vector; computing features from raw BVP/EDA server-side is future work.
- **`docker compose up` is provided but was not runtime-verified in this environment** (no Docker available here); the compose/Dockerfile are syntactically valid and the migration entrypoint is standard.

---

## 📓 Runbook

- **Rotate a secret (`JWT_SECRET` / `CHAT_ENCRYPTION_KEY`):** generate a new value (commands in `.env.example`), update the secret store, and roll the backend. Rotating `JWT_SECRET` invalidates all existing tokens (users re-login). Rotating `CHAT_ENCRYPTION_KEY` makes previously-encrypted chat rows undecryptable — keep the old key for read-back or plan a re-encryption migration.
- **Read logs & metrics:** logs are JSON in prod — filter by `request_id` to trace a request or `user_id` for a user. Scrape `GET /metrics` (Prometheus). A rising `thrive_crisis_events_total` or `thrive_llm_calls_total{result="fallback"}` (LLM degraded to CBT scripts) are the first things to watch.
- **A crisis `SafetyEvent`:** written (encrypted excerpt) in the same transaction as the flagged chat turn. Set `ADMIN_API_KEY` and read the audit trail at `GET /admin/safety-events` with the `X-Admin-Api-Key` header (the route is a 404 until the key is set). These represent users who wrote crisis language and received the referral response — review per your escalation policy.
- **Roll back a migration:** `cd backend && alembic downgrade -1` (or to a specific revision). Under Docker, the entrypoint runs `alembic upgrade head` on boot; to roll back, exec into the container or run alembic against `DATABASE_URL` from a maintenance shell.
- **Verify durable state (prod):** with Redis up, mint a token, restart the worker, and confirm a revoked/rotated token stays rejected — the denylist survives because it lives in Redis.
- **TLS:** terminate TLS at your reverse proxy/load balancer; the app assumes HTTPS in prod (HSTS is emitted) but does not terminate TLS itself.

---

## 🔎 API docs

Interactive OpenAPI docs are served at **`/docs`** (Swagger UI) and **`/redoc`**. Routes are tagged (`auth`, `chat`, `dashboard`, `physiological`, `sessions`, `admin`, `meta`) with response models; the duplicated legacy `POST /chat/message` endpoint has been removed in favor of the single `POST /chat` contract.

---

Made with 💚 to make mental wellness proactive, not reactive.
