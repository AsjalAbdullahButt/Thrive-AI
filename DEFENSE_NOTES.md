# Thrive-AI — Defense Notes

Crisp, spoken-answer one-liners for the FYP viva. Each is honest and defensible.

---

## Architecture & technology choices

**Why MySQL, not PostgreSQL?**
> "We use MySQL 8 with the async `aiomysql` driver throughout — backend, ORM, and deployment. It covers our relational needs (users, sessions, readings, chat, audit) with first-class async SQLAlchemy support, and it's what we deployed and tested against. There is no PostgreSQL anywhere in the implementation."

**Why a Random Forest, not a CNN-LSTM?**
> "Our features are already engineered HRV/EDA window statistics, not raw time-series — so a deep temporal model has little to exploit and a lot to overfit on only 15 subjects. A Random Forest is strong on tabular features, trains in seconds, is interpretable (we can show feature importance), and ships as a 3 MB artifact that runs server-side with no GPU. For an FYP-scale dataset it's the honest, defensible choice."

**Does stress come from heart rate?**
> "No — raw HR alone is a weak stress signal. The model is driven mainly by **HRV** (RMSSD, SDNN, pNN50, HF power) and **electrodermal** features (mean SCL, SCR peaks/amplitude). HR is one of eight features; skin-conductance level and HRV dominate the importance."

**What's your real accuracy?**
> "Two numbers. Stratified 5-fold cross-validation gives the optimistic figure (~mid/high-70s%), but that leaks windows from the same subject across folds. The number we actually defend is **Leave-One-Subject-Out: ~65% accuracy (0.649 ± 0.142), macro-F1 ~0.59** — that's true generalization to an unseen person, which is the realistic deployment scenario. We report LOSO precisely because it's the harder, honest metric."

**Is the sensor data real?**
> "We have no physical wearable, so we're honest about it: the app streams a **curated, labelled replay of real WESAD windows** (baseline/stress/amusement) through the *real* `/physiological/estimate` endpoint. The model genuinely runs on each window and the dashboard reflects its output. The UI explicitly labels it **'Simulated sensor stream (WESAD replay)'** — honesty is a defense asset, and swapping in a real BLE sensor later is a drop-in change behind the same endpoint."

---

## The 15 hardening items — how each was addressed

| # | Flaw | Resolution |
| --- | --- | --- |
| 1 | App used mock data, not the backend | Live feature repositories + screens render real `/dashboard`, `/sessions`, `/physiological`, `/auth/me` data with loading/empty/error states. |
| 2 | Model never ran in the app | WESAD replay streams windows to `/physiological/estimate`; readings persist; dashboard/chat reflect real RF output. |
| 3 | Dead-end password reset | Real flow: `forgot-password` → `verify-otp` → `reset-password` (single-use OTP, signed short-lived reset token, rate-limited). |
| 4 | No retry / offline awareness | Dio retry interceptor (idempotent GETs, 300/900ms backoff) + `connectivity_plus` offline banner. |
| 5 | Abuse-prone endpoints | `slowapi` per-route limits keyed by JWT subject or IP. |
| 6 | Easily-evaded crisis screen | Input normalization (de-leetspeak, punctuation strip, elongation collapse) + encrypted `safety_events` audit trail + admin escalation route. |
| 7 | Boots with insecure secret | `JWT_SECRET` validator (non-empty, not placeholder, ≥32 chars); prod requires safe CORS + chat key. |
| 8 | Chat stored in plaintext | Fernet `EncryptedText` SQLAlchemy type — ciphertext at rest, plaintext to the owner only. |
| 9 | No logout/revocation | JWT `jti` + denylist; `POST /auth/logout` revokes for the token's remaining lifetime. |
| 10 | Weak password / brute force | Policy (≥8, letter+digit) + `LOGIN_LIMIT` brute-force throttle. |
| 11 | Unbounded LLM cost | Per-user daily LLM call cap; over-cap returns the CBT fallback (no error). |
| 12 | No empty/error UX | Reusable `AsyncLoader` / `EmptyState` / `ErrorRetry` widgets across all data screens. |
| 13 | Silent session-expiry bounce | One-shot `expiredReason` + themed snackbar on the 401 redirect. |
| 14 | Accessibility / input gaps | `Semantics` labels, 4000-char chat counter + send-gating, 48dp targets, confirmation dialogs. |
| 15 | Report ↔ impl drift & ops gaps | MySQL reconciled (no Postgres), `X-Request-ID` logging, `/ready` probe, `MIGRATIONS.md`, this defense pack. |

---

## Graceful-degradation invariants (worth stating proactively)

> "The system never hard-fails on optional infrastructure: **Redis down** → in-process cache; **no LLM key / quota hit** → local CBT fallback; **model gates traffic** via `/ready`; **crisis** is screened *before* the LLM is ever called. These were preserved throughout the hardening."
