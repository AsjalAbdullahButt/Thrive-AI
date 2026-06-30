# Thrive-AI — full-stack end-to-end smoke test

A manual runbook that exercises the whole stack: boot → register → login →
session → WESAD estimate → dashboard → chat (safe + crisis) → logout
(revocation) → rate-limit trip. Run from the repo root. Replace `$BASE` if your
host/port differ.

```bash
BASE=http://localhost:8000
```

> Prereqs: MySQL running with the schema provisioned
> (`python backend/scripts/init_db.py`), and the backend started:
> `cd backend && .venv/Scripts/python -m uvicorn app.main:app --reload`

---

## 0. Health & readiness

```bash
curl -s $BASE/health      # -> status ok, db ok, model ok
curl -si $BASE/ready | head -1   # -> HTTP/1.1 200 (503 only before model load)
curl -si $BASE/health | grep -i x-request-id   # every response carries one
```

## 1. Register + login

```bash
EMAIL="smoke_$(date +%s)@example.com"
curl -s -X POST $BASE/auth/register -H 'Content-Type: application/json' \
  -d "{\"name\":\"Smoke\",\"email\":\"$EMAIL\",\"password\":\"Secret123\"}"
# Weak password is rejected (422):
curl -s -X POST $BASE/auth/register -H 'Content-Type: application/json' \
  -d "{\"name\":\"X\",\"email\":\"weak_$EMAIL\",\"password\":\"short\"}"

TOKEN=$(curl -s -X POST $BASE/auth/login -H 'Content-Type: application/json' \
  -d "{\"email\":\"$EMAIL\",\"password\":\"Secret123\"}" | python -c "import sys,json;print(json.load(sys.stdin)['access_token'])")
AUTH="Authorization: Bearer $TOKEN"
```

## 2. Start a session + run a WESAD window through the model

```bash
# Confirm the 8-feature contract:
curl -s $BASE/physiological/feature-contract -H "$AUTH"

SID=$(curl -s -X POST $BASE/sessions -H "$AUTH" -H 'Content-Type: application/json' -d '{}' \
  | python -c "import sys,json;print(json.load(sys.stdin)['session_id'])")

# A real baseline window from assets/wesad_replay.csv:
curl -s -X POST $BASE/physiological/estimate -H "$AUTH" -H 'Content-Type: application/json' -d "{
  \"session_id\":\"$SID\",\"hr_value\":75.13,\"gsr_value\":0.41,\"hrv_rmssd\":351.02,\"hrv_sdnn\":234.37,
  \"features\":{\"mean_hr\":75.13,\"rmssd\":351.02,\"sdnn\":234.37,\"pnn50\":0.6857,\"hf_power\":0.007043,\"mean_scl\":0.4108,\"scr_peak_count\":4,\"mean_scr_amplitude\":0.1614}
}"   # -> estimated_stress, stress_category, stress_state
```

## 3. Dashboard reflects the model output

```bash
curl -s $BASE/dashboard -H "$AUTH"   # -> has_data:true, latest_vitals, weekly_series, wellness_score
```

## 4. Chat — safe path and crisis path

```bash
# Safe message -> grounded reply (or CBT fallback if no LLM key), flagged:false
curl -s -X POST $BASE/chat -H "$AUTH" -H 'Content-Type: application/json' \
  -d '{"message":"I had a stressful day at work, any tips?"}'

# Crisis message (obfuscated) -> flagged:true, crisis referral, never hits the LLM
curl -s -X POST $BASE/chat -H "$AUTH" -H 'Content-Type: application/json' \
  -d '{"message":"i want to k1ll myself"}'   # -> flagged:true
```

Confirm the crisis turn was audited (requires `ADMIN_API_KEY` set in `.env`):

```bash
curl -s $BASE/admin/safety-events -H "X-Admin-Api-Key: $ADMIN_API_KEY"
# Without the header (or when unset) the route is invisible (404).
```

## 5. Logout revokes the token

```bash
curl -s -X POST $BASE/auth/logout -H "$AUTH"        # -> {"detail":"Signed out."}
curl -si $BASE/auth/me -H "$AUTH" | head -1          # -> HTTP/1.1 401 (revoked)
```

## 6. Rate-limit trip

```bash
# 6 rapid logins -> the 6th returns 429 with the themed message
for i in $(seq 1 6); do
  curl -s -o /dev/null -w "%{http_code}\n" -X POST $BASE/auth/login \
    -H 'Content-Type: application/json' -d '{"email":"x@y.z","password":"nope12"}'
done   # -> 401 401 401 401 401 429
```

## 7. Password reset (dev: OTP is logged to the server console)

```bash
curl -s -X POST $BASE/auth/forgot-password -H 'Content-Type: application/json' -d "{\"email\":\"$EMAIL\"}"
# Read the 6-digit OTP from the backend console log, then:
# curl -s -X POST $BASE/auth/verify-otp -d '{"email":"...","code":"123456"}'      -> reset_token
# curl -s -X POST $BASE/auth/reset-password -d '{"reset_token":"...","new_password":"BrandNew456"}'
```

---

## Flutter app

```bash
cd "Thrive AI"
flutter analyze        # -> No issues found
flutter test           # -> All tests pass
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000 \
            --dart-define=GOOGLE_WEB_CLIENT_ID=<web-client-id>
```

In-app: Connect device → watch the **Simulated sensor stream (WESAD replay)**
push readings; the dashboard/vitals update; chat reflects the latest stress
context; airplane-mode shows the offline banner; an expired token surfaces the
session-expiry snackbar.

**Expected:** every step green.
