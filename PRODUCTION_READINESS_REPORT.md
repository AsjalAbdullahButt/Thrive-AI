# PRODUCTION_READINESS_REPORT.md

Thrive AI production-readiness pass, executed 2026-07-03 per the master prompt
(Phases 0–8, verification gate at the end of each phase). Companion documents:
[AUDIT_BASELINE.md](AUDIT_BASELINE.md) (Phase 0 ground truth) and
[SECURITY_CONTROLS.md](SECURITY_CONTROLS.md) (Phase 7 threat→control map).

---

## Phase 0 — Baseline audit (no code changes)

**Changed**: `AUDIT_BASELINE.md` (new).

**Verification**:
- `backend/.venv/Scripts/python.exe -c "import app.main"` → `IMPORT OK`
  (with the expected `CHAT_ENCRYPTION_KEY not set — generated an EPHEMERAL dev key` warning).
- `flutter analyze` → `No issues found! (ran in 82.4s)`
- `flutter test` → `00:05 +37: All tests passed!`

All 23 endpoints, 7 repositories, and 8 mock files catalogued with file:line
references verified against real decorators.

---

## Phase 1 — App identity: "Thrive AI" everywhere

**Changed**:
- `Thrive AI/pubspec.yaml` — `name: frontend` → `thrive_ai`, real description.
- 5 test files — `package:frontend/...` → `package:thrive_ai/...` (lib/ uses relative imports; verified exhaustively).
- `android/app/build.gradle.kts` — namespace/applicationId → `com.thriveai.app`; release signing from `android/key.properties` with debug fallback + build-log warning; `isMinifyEnabled` + `isShrinkResources` + `proguard-rules.pro` (new).
- `MainActivity.kt` moved `com/example/frontend/` → `com/thriveai/app/`, package declaration updated.
- `android/key.properties.example` (new); `key.properties`/`*.jks` already gitignored (verified).
- `android/app/src/main/res/xml/network_security_config.xml` (new): cleartext off by default, debug-only overrides for 10.0.2.2 / 127.0.0.1 / localhost; referenced from `AndroidManifest.xml`.
- `ios/Runner/Info.plist` — `CFBundleName` → `Thrive AI`. **Deviation from spec**: the master prompt claimed `CFBundleExecutable` contained a literal `6.0`; in reality it was already `$(EXECUTABLE_NAME)` — no fix needed (reality wins per the global rules). `CFBundleDisplayName` was already `Thrive AI` (verified, unchanged).
- `web/index.html` + `web/manifest.json` — title/name/short_name/description → Thrive AI.
- `windows/CMakeLists.txt`, `runner/Runner.rc`, `runner/main.cpp` — binary `thrive_ai`, display strings `Thrive AI`.
- (Phase 8 sweep) `ios/Runner.xcodeproj/project.pbxproj` — `PRODUCT_BUNDLE_IDENTIFIER` → `com.thriveai.app` / `.RunnerTests`.

**Verification**: `grep -rn "package:frontend"` → 0 hits; `grep -rn "com.example.frontend" "Thrive AI/android"` → only a gitignored Gradle binary cache; `flutter analyze` clean; `flutter test` 37/37.

```text
web/index.html:21/26/32, web/manifest.json:2/3/8, ios/Runner/Info.plist:10/22,
android/app/src/main/AndroidManifest.xml:8 — all show "Thrive AI"
```

---

## Phase 2 — Network layer: dedupe + TTL cache + JWT pre-check

**Changed**:
- `lib/core/network/api_client.dart` — `_inflight` map + TTL `_cache` (key: path + sorted query); new `getJsonCached` / `getListCached` (20s default TTL) and `invalidate(path)`; cache cleared on any auth change so accounts never see each other's rows; local JWT `exp` pre-check in the request interceptor (malformed tokens treated as not-expired — server stays authoritative).
- Repositories switched to cached GETs: `DashboardRepository.fetch` (`/dashboard`), `VitalsRepository.readingsForSession` + `latest`, `SessionRepository.list`, `ProfileRepository.me` (`/auth/me`). `AnalyticsRepository` benefits transitively (it delegates to `DashboardRepository.fetch()` — the concrete duplicate `/dashboard` hit from the audit is now served from cache).
- Invalidations after mutations: `POST /sessions` and `PATCH /sessions/{id}/end` → `/sessions` + `/dashboard`; `POST /physiological/estimate` → `/dashboard` + that session's readings path.
- GET-only retry interceptor untouched; no retries added to writes.

**Verification**: `test/api_dedupe_test.dart` (new, 4 tests, counting `HttpClientAdapter`) proves two concurrent `getJsonCached('/x')` calls produce exactly one fetch, TTL serving, invalidation, and per-path isolation. `flutter analyze` clean; `flutter test` `+41: All tests passed!`.

---

## Phase 3 — Mock data retirement

**Changed** (per the pre-made decisions):
1. **Notifications** — new `notifications_source.dart` derives items client-side from live data only: elevated-stress insight (links `rec-stress`), vitals-updated sync item, latest completed session achievement (uses real `postStress` vs `preStress`). Screen loads via `AsyncLoader` with an injectable test loader; empty derivation shows the existing empty state. `notifications_mock.dart` **deleted**.
2. **Recommendations** — `recommendations_mock.dart` → **`recommendations_static.dart`**, class `RecommendationsStatic`, documented as intentional local content. The live, model-grounded insight from `/dashboard` (`services/insights.py`) is already surfaced on the dashboard insight card, which deep-links into these static tips.
3. **Medical History** — new `medical_history_store.dart`: local-only persistence in `flutter_secure_storage` under key `medical_history_v1` (JSON list), marked "backend integration deferred"; `MedicalEvent` gained `toJson`/`fromJson`; screen reads the store (empty store → existing empty state; no fabricated records seeded). `medical_history_mock.dart` **deleted**.
4. **Profile** — `profile_mock.dart` → **`profile_static.dart`** keeping only the doc-comment-sanctioned static UI bits (avatar emoji, wellness rings, wearable card, and `—` placeholders for phone/blood-type/height/weight which have no backend model). All fake fallbacks for live fields removed: profile header/details now render `/auth/me` data directly; the edit form prefills from the live `AuthSession` user instead of "Sarah Chen". Unused `UserProfile` model deleted.

**Remaining `*_mock.dart` files (justified, not retired)**: `analytics_mock.dart`, `chat_mock.dart`, `dashboard_mock.dart`, `vitals_mock.dart`. These were not in the phase's decision list; they hold static UI content for data with **no backend source** (sleep series, chat quick-replies/greeting, card styling shells that live values are injected into), each documented by in-code comments (e.g. `analytics_screen.dart:23`, `dashboard_screen.dart:69-70`).

**Verification**: `grep -rn "mock"` over `lib/` shows only the justified files above plus comments; `flutter analyze` clean; `flutter test` 41/41 including render tests for every touched screen (Notifications now injects a test loader; MedicalEventDetail uses an inline sample event).

---

## Phase 4 — Backend hardening + refresh tokens

**Changed**:
- `app/main.py` — security-headers middleware (nosniff / DENY / no-referrer on everything, `Cache-Control: no-store` on `/auth/*`, HSTS only in `ENV=prod`); `GZipMiddleware(minimum_size=1024)`; 413 body-size cap at 1 MB.
- `app/security.py` (extended, not rewritten) — `create_refresh_token` (30-day, `type: "refresh"`, own `jti`), `decode_refresh_claims`; `_decode_claims` now rejects refresh/purpose tokens as session credentials.
- `app/schemas/auth.py` — `Token`/`GoogleAuthResponse` gain optional `refresh_token` (old clients unaffected); new `RefreshRequest`/`RefreshResponse`/`LogoutRequest`.
- `app/routers/auth.py` — login/google responses include refresh tokens; new `POST /auth/refresh` (rate-limited `REFRESH_LIMIT = 10/minute`) verifying type + revocation, rotating via the existing jti denylist; `/auth/logout` also revokes the refresh token from its optional body. **Deviation from spec**: `/auth/register` returns `UserOut` (201) and has never issued tokens, so there is no token field to extend there — clients log in after registering.
- `app/rate_limit.py` — Redis-backed `storage_uri` when `REDIS_URL` is reachable at import (1s probe), else in-memory with a per-process warning. No limit values changed.
- Flutter — `TokenStorage` stores the refresh token (secure store); `AuthSession` restores/rotates it; `ApiClient` 401 interceptor attempts ONE silent refresh (shared in-flight future prevents stampedes; one-replay guard prevents loops) before the existing expiry flow; the Phase-2 expiry pre-check also tries the silent refresh before signing out; `GoogleAuthService.signOut` best-effort revokes both tokens server-side.

**Verification** (booted `uvicorn app.main:app`, real `.env`):

```text
curl -si localhost:8000/health →
  x-content-type-options: nosniff / x-frame-options: DENY / referrer-policy: no-referrer

Scripted sequence:
  register: 201 · login: 200 cache-control: no-store · login returns refresh_token: True
  refresh: 200 · rotated (new tokens differ): True · old refresh reused → 401
  authorized /auth/me with new access: 200 · refresh token used as access → 401
  logout: 200 · access after logout → 401 · refresh after logout → 401
```

`flutter analyze` clean, `flutter test` 41/41 after the client changes.

---

## Phase 5 — Backend test suite + Alembic

**Changed**:
- `backend/tests/` (new): `conftest.py` (env forced to aiosqlite before app import — no MySQL/Redis/.env/ML artifact needed; `get_db` overridden with a fresh per-test SQLite DB; in-process cache + heuristic guardrail on `app.state`; limiter disabled by default), `test_auth.py` (register/409/login/JWT round-trip/refresh rotation/revocation/weak-secret boot refusal via direct `Settings` instantiation → `ValidationError`), `test_rate_limit.py` (6th login → 429 with the handler's exact JSON body), `test_crypto.py` (Fernet round-trip + legacy-plaintext tolerance), `test_guardrail.py` (crisis phrase returns `CRISIS_RESPONSE` with the LLM monkeypatched to fail-if-called; leetspeak normalization units), `test_health.py` (`/health` + `/ready` shapes, security headers, no-store, 413), `test_ownership.py` (user B gets 404 on user A's session/readings/end).
- `backend/pytest.ini` (asyncio_mode=auto), `backend/alembic/` via `alembic init -t async`: `env.py` imports `app.models` → `Base.metadata`, URL from `settings.DATABASE_URL` at runtime; initial autogenerated migration `8df4ae73c0e4` creating all 5 tables (autogen emitted `EncryptedText()` without an import — corrected to `sa.Text()`, the true DB-level type).
- `requirements.txt` — pinned `alembic==1.18.5`, `pytest==9.1.1`, `pytest-asyncio==1.4.0`, `httpx==0.28.1`, `aiosqlite==0.22.1`; `MIGRATIONS.md` updated (create_all stays for dev, Alembic is the prod path, `init_db.py` kept).

**Verification**:

```text
python -m pytest -q → 21 passed in 8.78s
DATABASE_URL=sqlite+aiosqlite:///<scratch>/alembic_upgrade.db alembic upgrade head →
  Running upgrade  -> 8df4ae73c0e4, initial schema (users, sessions,
  physiological_readings, chat_interactions, safety_events)
```

---

## Phase 6 — CI pipeline

**Changed**: `.github/workflows/ci.yml` (new) — three jobs on push/PR to main, no deploy steps:
1. **backend**: Python 3.12, `pip install -r backend/requirements.txt`, `python -m pytest -q` (working-directory backend), `pip-audit -r backend/requirements.txt || true` (report-only, results printed).
2. **flutter**: stable channel, `flutter pub get`, `flutter analyze --fatal-infos`, `flutter test` (working-directory "Thrive AI").
3. **secrets-scan**: `gitleaks/gitleaks-action@v2` (fetch-depth 0).

**Verification**: YAML parse → `YAML OK — 3 jobs: backend, flutter, secrets-scan`. Every runnable command executed locally: pytest 21/21, `flutter analyze --fatal-infos` → `No issues found!`, `flutter test` 41/41, `pip-audit` ran (finding below). The gitleaks job is a GitHub-hosted action with no local binary installed — not locally runnable; validated by YAML parse only.

**pip-audit finding (report-only)**: `starlette 0.47.3` has 7 published advisories (incl. CVE-2025-62727, PYSEC-2026-161/248/249); fixes land in 0.49.1 / 1.x. The repo deliberately pins `starlette>=0.46,<0.48` for FastAPI compatibility (see the comment in `requirements.txt`). **Deferred**: bumping across that boundary is a compatibility-risk change outside this pass's minimal-diff mandate — recommend validating FastAPI 0.138 against starlette 0.49.x and raising the bound in a dedicated change.

---

## Phase 7 — Threat-model verification

**Changed**: `SECURITY_CONTROLS.md` (new) — 23-row Threat → Control → File:Line → Verified-by table; every reference opened and checked. Notable verifications: only `text()` SQL is `/health`'s `SELECT 1` (main.py:167); OTP is single-use (deleted on verify, auth.py:309) with enumeration-safe generic responses; admin route is 404-gated with `secrets.compare_digest` and `ADMIN_API_KEY` never logged; crisis excerpts and chat content are Fernet-encrypted at rest. README gained a "Dependency hygiene" note (`flutter pub outdated`). **No missing controls required code fixes** — everything Phase 4–6 didn't already add was verifiably present.

---

## Phase 8 — Final sweep

**Changed**: `backend/scripts/smoke.py` (new), README run instructions (package name, `--dart-define` for `API_BASE_URL` + `GOOGLE_WEB_CLIENT_ID`, OAuth re-registration warning), `GOOGLE_OAUTH_SETUP.md` updated to `com.thriveai.app` (+ release-SHA-1 note), iOS `project.pbxproj` bundle ids fixed, this report.

**Verification**:

```text
flutter analyze → No issues found!
flutter test    → 00:04 +41: All tests passed!
python -m pytest -q → 21 passed
smoke.py (server booted with ANTHROPIC_API_KEY="") →
  16/16 PASS: health · register · login(+refresh) · refresh rotation ·
  start session · feature contract (8 features) · POST reading (Low, amused 0.85) ·
  GET /dashboard (has_data: true) · chat turn = CBT fallback reply, not an error ·
  logout · revoked access → 401 · revoked refresh → 401
APK: flutter build apk --debug — see below
grep package:frontend → 0 hits · grep com.example.frontend → 0 hits in any
  build/source file (remaining mentions are historical notes in AUDIT_BASELINE.md
  and rename documentation in README/GOOGLE_OAUTH_SETUP.md)
```

**APK identity check** — `flutter build apk --debug` completed
(`√ Built build\app\outputs\flutter-apk\app-debug.apk`, Gradle assembleDebug 437.3s);
the packaged manifest
(`build/app/intermediates/packaged_manifests/debug/processDebugManifestForPackage/AndroidManifest.xml`)
confirms:

```text
package="com.thriveai.app"
android:label="Thrive AI"
networkSecurityConfig="@xml/network_security_config"
```

## Deferred items (with justification)

| Item | Why deferred |
| --- | --- |
| starlette CVE bump (≥0.49.1) | Deliberate `<0.48` compatibility pin; needs its own validated upgrade (see Phase 6). |
| Medical history backend | No backend model exists; spec pre-decided local-only storage. Add/edit UI is also absent upstream — the store exposes `add()`/`writeAll()` for when it lands. |
| Email/password login UI → backend | The Flutter app signs in via Google only; `/auth/login` etc. are live and tested server-side, but the login screen's email form and social buttons remain UI-level (pre-existing scope, untouched per minimal-diff). |
| Analytics sleep/wellness series, chat quick-replies, wearable card | No backend source; kept as documented static UI content (Phase 3 notes). |
| iOS/desktop release config beyond naming | Spec scoped release packaging work to Android (signing/minify); other platforms got identity/branding only. |
