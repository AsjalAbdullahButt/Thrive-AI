# Thrive AI — Validation Report

Covers the build run: model-grounded chatbot, Google Sign-In (no Firebase),
input validation, and voice input — wired into the existing UI without restyle.

## Environment note
This report separates **verified here** (static analysis, unit/widget tests,
backend route/logic smoke tests) from **needs your runtime environment** (live
Google sign-in, MySQL persistence, live LLM, on-device mic). The latter can't be
exercised in a headless dev box and are listed as explicit TODOs.

---

## ✅ Verified in this environment

| Area | Check | Result |
|---|---|---|
| Frontend | `flutter analyze` (whole project) | **No issues** |
| Frontend | `flutter test` (28 tests: 27 screen-render + button) | **All pass** |
| No UI regression | Every screen renders at 360×640 with no layout errors | **Pass** |
| Backend | App imports; routers register (FastAPI 0.138 lazy router) | **Pass** |
| Backend | `/auth/google` registered; 503 when unconfigured (no crash) | **Pass** |
| Backend | `/chat` registered, JWT-protected (401 without token) | **Pass** |
| ML | `model.joblib` loads once; 8 features in trained order | **Pass** |
| ML | label semantics confirmed `{0:baseline,1:stress,2:amusement}` | **Confirmed** |
| ML | `predict()` returns argmax `stress_state` + `confidence` | **Pass** |
| Safety | crisis text scores 0.95 ≥ 0.85 → intercepts; normal text 0.0 | **Pass** |
| LLM | grounded replies differ by `stress_state`; missing key degrades | **Pass** |

### Acceptance checklists (by phase)
- **P1 Identity** — name "Thrive AI" (Android+iOS); on-brand launcher icon set; no screen changed. ✅
- **P2 Networking** — `INTERNET`/`ACCESS_NETWORK_STATE`; Dio client w/ bearer + 401→logout interceptors; JWT in secure storage; `AuthSession` restore on splash. ✅
- **P3 Google auth** — `google_sign_in` v7 on "Get Started Free" → `/auth/google` (verified w/ `google-auth`, issuer+audience) → app JWT → shell; sign-out clears session+Google. ✅ (live test gated)
- **P4 Validation** — `validators.dart`; inline themed errors across Login/Signup(×3)/Forgot/Reset/Edit Profile; OTP digit+length gated. ✅
- **P5 Chat backend** — `POST /chat` resolve-or-create session (never blocks) → stress context → **safety-first** → grounded LLM → graceful fallback → persist. ✅ (DB round-trip gated)
- **P6 Chat frontend** — wired to `/chat`; typing indicator; inline retry on failure; no restyle. ✅
- **P7 Voice** — `speech_to_text` in the existing mic; live partial transcript → auto-send via same `/chat`; permission UX; manifest/Info.plist updated. ✅ (device gated)

---

## ⏳ Needs your runtime environment (TODO to fully validate)

1. **Google live sign-in** — create the OAuth clients ([GOOGLE_OAUTH_SETUP.md](GOOGLE_OAUTH_SETUP.md)),
   set `GOOGLE_WEB_CLIENT_ID` in `backend/.env`, and run the app with
   `--dart-define=GOOGLE_WEB_CLIENT_ID=…`. Then verify: tap → Google sheet →
   lands on the shell; cancel = no error; sign-out returns to landing.
2. **Chat DB round-trip** — start MySQL (`backend/.env` `DATABASE_URL`), run
   `python -m scripts.init_db` if needed, then send a chat turn and confirm a
   row in `chat_interactions` (and a crisis turn persists with `safety_flag=1`).
3. **Live LLM** — set `ANTHROPIC_API_KEY` to see model-authored replies; without
   it the grounded templated fallback is used (already verified).
4. **Voice on device** — run on a physical Android/iOS device, grant the mic
   prompt, confirm live transcription reaches the assistant.

### How to run
```bash
# Backend
cd backend && pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# App (Android emulator -> 10.0.2.2 reaches the host)
cd "Thrive AI"
flutter run \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000 \
  --dart-define=GOOGLE_WEB_CLIENT_ID=<your-web-client-id>.apps.googleusercontent.com
```

---

## Defense explainer
The **Random Forest** infers the user's stress state from HRV (RMSSD, SDNN,
pNN50, HF power) and electrodermal (SCL, SCR) features; that state
(`calm` / `stressed` / `amused`, from the model's `{baseline, stress, amusement}`
classes) conditions the **LLM's system prompt**, so the model **grounds every
chatbot reply**. The LLM phrases non-medical, supportive guidance; a **safety
guard screens crisis content before the model is ever called**, returning a fixed
compassionate referral instead. If the LLM key is missing or the call fails, the
chat degrades to a warm, state-keyed templated reply — it never errors out — and
every turn is persisted to `chat_interactions`.
```
wearable features → RandomForest → stress_state ──► LLM system prompt ──► reply
                                          │ (crisis? ) ─► safety referral (no LLM)
```

## Open recommendations (not implemented — scope)
- Wire the **Login screen's Google button** to the same `GoogleAuthService`
  (currently still the mock) for consistency.
- Optional: surface `stress_state` subtly in the chat header chip (left as-is to
  avoid conflating it with the user-logged mood pill).
