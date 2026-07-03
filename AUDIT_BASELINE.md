# AUDIT_BASELINE.md — Thrive AI Production Readiness Ground Truth

Generated: 2026-07-03 (Phase 0, no code changes). All file:line references verified against actual source.

## Baseline command results

- `backend/.venv/Scripts/python.exe -c "import app.main"` → **IMPORT OK** (warning: `CHAT_ENCRYPTION_KEY not set — generated an EPHEMERAL dev key`). Note: system `python` lacks fastapi; the project venv at `backend/.venv` must be used.
- `flutter analyze` (in `Thrive AI/`) → **No issues found! (ran in 82.4s)**
- `flutter test` (in `Thrive AI/`) → **All tests passed!** (37 tests, includes `screen_render_test.dart`)

## Backend files (`backend/app/`)

```
__init__.py
config.py
database.py
deps.py
main.py
rate_limit.py
redis_client.py
security.py
utils.py
models/__init__.py, base.py, chat_interaction.py, physiological_reading.py, safety_event.py, session.py, user.py
routers/__init__.py, admin.py, auth.py, chat.py, dashboard.py, physiological.py, sessions.py
schemas/__init__.py, auth.py, chat.py, dashboard.py, physiological.py, session.py
services/__init__.py, crypto.py, insights.py, llm_service.py, ml_service.py, safety_guardrail.py
```

## Endpoints (prefix + path + method + auth + rate limit)

Rate limit constants (`rate_limit.py:30-38`): LOGIN `5/minute`, REGISTER `3/minute`, GOOGLE `10/minute`, CHAT `20/minute`, ESTIMATE `60/minute`, FORGOT `3/minute`, VERIFY_OTP `10/minute`, RESET `5/minute`.

| Method | Path | Auth | Rate limit | Decorator |
|---|---|---|---|---|
| POST | /auth/register | none | REGISTER_LIMIT | routers/auth.py:66-67 |
| POST | /auth/login | none | LOGIN_LIMIT | routers/auth.py:91-92 |
| POST | /auth/google | none | GOOGLE_LIMIT | routers/auth.py:115-116 |
| GET | /auth/me | JWT (`get_current_user`) | — | routers/auth.py:199 |
| POST | /auth/logout | JWT | — | routers/auth.py:204 |
| POST | /auth/forgot-password | none | FORGOT_LIMIT | routers/auth.py:217-218 |
| POST | /auth/verify-otp | none | VERIFY_OTP_LIMIT | routers/auth.py:242-243 |
| POST | /auth/reset-password | none | RESET_LIMIT | routers/auth.py:262-263 |
| POST | /sessions | JWT | — | routers/sessions.py:53 |
| GET | /sessions | JWT | — | routers/sessions.py:73 |
| GET | /sessions/{session_id} | JWT | — | routers/sessions.py:92 |
| PATCH | /sessions/{session_id}/end | JWT | — | routers/sessions.py:110 |
| GET | /physiological/feature-contract | **none** (only `get_ml` dep) | — | routers/physiological.py:21 |
| POST | /physiological/estimate | JWT | ESTIMATE_LIMIT | routers/physiological.py:31-32 |
| GET | /physiological/sessions/{session_id}/readings | JWT | — | routers/physiological.py:89 |
| POST | /chat | JWT | CHAT_LIMIT | routers/chat.py:120-121 |
| POST | /chat/message | JWT | CHAT_LIMIT | routers/chat.py:202-203 |
| GET | /chat/sessions/{session_id}/history | JWT | — | routers/chat.py:280 |
| GET | /dashboard | JWT | — | routers/dashboard.py:20 |
| GET | /admin/safety-events | `require_admin` (X-Admin-Key, 404-gated) | — | routers/admin.py:38-40 |
| GET | /health | none | — | main.py:116 |
| GET | /ready | none | — | main.py:149 |
| GET | / | none | — | main.py:161 |

Middleware (main.py): `SlowAPIMiddleware` (line 69), `CORSMiddleware` (line 83), one custom `@app.middleware("http")` request-context middleware (line 86). **No security headers, no GZip, no body-size limit yet** (Phase 4 targets).

There is **no `POST /auth/refresh`** endpoint yet (Phase 4 target). `/auth/logout` exists at routers/auth.py:204.

## Flutter repositories → endpoints

| Repository | File | Endpoint(s) |
|---|---|---|
| ChatRepository | lib/features/chat/data/chat_repository.dart | POST `/chat` (line 37-38) |
| DashboardRepository | lib/features/dashboard/data/dashboard_repository.dart | GET `/dashboard` (line 90, `getJson`) |
| AnalyticsRepository | lib/features/analytics/data/analytics_repository.dart | delegates to `DashboardRepository.instance.fetch()` (line 48) → duplicate `/dashboard` hit |
| ProfileRepository | lib/features/profile/data/profile_repository.dart | GET `/auth/me` (line 41) |
| SessionRepository | lib/features/sessions/data/session_repository.dart | POST `/sessions` (89-90), GET `/sessions` (100-101), GET `/sessions/{id}` (111), PATCH `/sessions/{id}/end` (116-117) |
| EstimateRepository | lib/features/vitals/data/estimate_repository.dart | GET `/physiological/feature-contract` (53-54), POST `/physiological/estimate` (78-79) |
| VitalsRepository | lib/features/vitals/data/vitals_repository.dart | GET `/physiological/sessions/{id}/readings` (52-53), GET `/dashboard` (63) |

Also in vitals/data: `wesad_replay_source.dart`, `wesad_stream_controller.dart` (local WESAD replay stream, no backend calls).

## Mock files → importing screens

| Mock file | Imported by |
|---|---|
| features/analytics/data/analytics_mock.dart | analytics_screen.dart |
| features/chat/data/chat_mock.dart | chat_screen.dart |
| features/dashboard/data/dashboard_mock.dart | dashboard_screen.dart |
| features/dashboard/data/notifications_mock.dart | notifications_screen.dart |
| features/medical_history/data/medical_history_mock.dart | medical_history_screen.dart |
| features/profile/data/profile_mock.dart | edit_profile_screen.dart, personal_details_screen.dart, profile_screen.dart, wearable_device_screen.dart |
| features/recommendations/data/recommendations_mock.dart | recommendation_detail_screen.dart |
| features/vitals/data/vitals_mock.dart | dashboard_screen.dart, vitals_screen.dart, vital_detail_screen.dart |

## Packaging identity (Phase 1 targets, current state)

- `pubspec.yaml` package name: `frontend` (all imports are `package:frontend/...`)
- Android applicationId: `com.example.frontend` (to become `com.thriveai.app`)
