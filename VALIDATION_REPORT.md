# Thrive-AI — Validation Report

Records how each hardening/connectivity phase was verified. Backend checks ran
against the FastAPI app (TestClient) with the live MySQL database; Flutter
checks ran via `flutter analyze` and `flutter test` (37 tests).

| Phase | Scope | Verification | Result |
| --- | --- | --- | --- |
| 1 | Rate limiting + LLM daily cap | 6× `POST /auth/login`; over-cap LLM guard | `[401×5, 429]` with the exact 429 message; over-cap → CBT fallback, **no** provider call, no counter bump | ✅ |
| 2 | Secret / startup safety | Construct `Settings` with bad/good values | empty/`CHANGE_ME`/<32-char secret rejected with descriptive errors; prod+localhost CORS rejected; dev boots | ✅ |
| 3 | Logout revocation + password policy | register→login→`/me`→logout→`/me`; weak passwords | reused token → **401**; 6-char / letter-only / digit-only rejected | ✅ |
| 4 | Chat encryption at rest | Insert chat turn; read raw cell; read history | raw MySQL cell is Fernet ciphertext (`gAAAAAB…`); owner reads plaintext; round-trip OK | ✅ |
| 5 | Guardrail + crisis audit | Obfuscated crisis inputs; admin route | `k1ll` / `kiiill` / `k.i.l.l` / `$uicide` all trip; normal → 0.0; 1 encrypted `safety_events` row written + decrypts; route 404 without key | ✅ |
| 6 | Prod-readiness | request-id, `/ready`, dev CORS | every response carries `X-Request-ID`; `/ready` 503→200; dev CORS echoes emulator origin | ✅ |
| 7 | Flutter repositories | `flutter analyze lib` | No issues found | ✅ |
| 8 | Live screens + states | `flutter analyze` + widget tests | loading / empty / error / data states verified for Dashboard; Vitals empty; Profile live name; 25 screen renders clean | ✅ |
| 9 | ML estimate + WESAD replay | Backend estimate test + replay asset test | contract matches; 2 WESAD windows run the RF model + persist; dashboard `has_data:true`; asset → 30 windows, 8 features, all 3 classes | ✅ |
| 10 | Resilience / a11y | Widget tests | chat counter + send-gating; confirm dialog returns true; session-expiry one-shot | ✅ |
| 11 | Password reset | Backend flow test | forgot (generic + dev OTP) → wrong code 400 → correct 200 → reused 400 → weak pw 422 → reset 200 → old login 401 / new login 200 | ✅ |
| 12 | Docs / reconciliation | grep + manual | zero PostgreSQL references in the codebase; README/DEFENSE_NOTES/MIGRATIONS/smoke runbook produced | ✅ |

## Test commands

```bash
# Backend (per-phase verification scripts were run via TestClient against MySQL)
cd backend && .venv/Scripts/python -c "import app.main"   # imports clean

# Flutter
cd "Thrive AI"
flutter analyze        # No issues found
flutter test           # All 37 tests passed
```

## Notes & honest limitations

- **PostgreSQL ↔ MySQL:** the implementation is MySQL-only; a `grep` for `postgres`
  across the codebase returns nothing. The FYP LaTeX report is **not part of this
  repository**, so any residual "PostgreSQL" wording there must be reconciled to
  "MySQL 8.0+ (aiomysql)" directly in the report (surgical edits, formatting
  unchanged) — it could not be edited from here.
- **Token denylist** uses the cache; with the in-process fallback (Redis down) it
  only survives the current process. With Redis it is durable. Documented in
  `security.py`.
- **Chat encryption dev key** is auto-generated and ephemeral if
  `CHAT_ENCRYPTION_KEY` is unset — rows won't decrypt across restarts in dev.
  Set the key in `.env` to persist; it is **required** in `prod`.
- **Visual fidelity:** Flutter data-state UI was validated by `flutter analyze`
  and widget tests; pixel-level fidelity on a device/emulator is recommended as a
  final manual pass.
- **Model labels:** the live backend artifact (`model.joblib`) is the 8-feature
  `{0:baseline, 1:stress, 2:amusement}` model; the older `rf_model.joblib`
  (10-feature) referenced in the ML section is the training-pipeline artifact.
