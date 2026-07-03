"""End-to-end smoke script (Phase 8).

Run against a booted backend (default http://localhost:8000):

    cd backend
    .venv/Scripts/python.exe scripts/smoke.py

Flow: register -> login -> refresh (rotation) -> POST a physiological reading
-> GET /dashboard -> chat turn (with no LLM key the CBT fallback must appear,
never an error) -> logout -> revoked tokens must get 401.

Exits non-zero on the first failed step.
"""
from __future__ import annotations

import os
import sys
import uuid

import httpx

BASE = os.environ.get("SMOKE_BASE_URL", "http://localhost:8000")

# Realistic calm-ish WESAD-scale values; keys are validated against the live
# model contract fetched from /physiological/feature-contract below.
SAMPLE_FEATURES = {
    "mean_hr": 72.5,
    "rmssd": 42.0,
    "sdnn": 55.0,
    "pnn50": 18.0,
    "hf_power": 900.0,
    "mean_scl": 4.2,
    "scr_peak_count": 3.0,
    "mean_scr_amplitude": 0.35,
}

passed = 0


def check(label: str, ok: bool, detail: str = "") -> None:
    global passed
    status = "PASS" if ok else "FAIL"
    print(f"[{status}] {label}" + (f" — {detail}" if detail else ""))
    if not ok:
        sys.exit(1)
    passed += 1


def main() -> None:
    email = f"smoke-{uuid.uuid4().hex[:8]}@example.com"
    pw = "Sm0keTest123"

    with httpx.Client(base_url=BASE, timeout=30) as c:
        r = c.get("/health")
        check("health", r.status_code == 200, r.json().get("status", ""))

        r = c.post(
            "/auth/register",
            json={"name": "Smoke Test", "email": email, "password": pw},
        )
        check("register", r.status_code == 201)

        r = c.post("/auth/login", json={"email": email, "password": pw})
        check("login", r.status_code == 200)
        tokens = r.json()
        check("login returns refresh_token", bool(tokens.get("refresh_token")))

        r = c.post("/auth/refresh", json={"refresh_token": tokens["refresh_token"]})
        check("refresh rotation", r.status_code == 200)
        pair = r.json()
        access, refresh = pair["access_token"], pair["refresh_token"]
        auth = {"Authorization": f"Bearer {access}"}

        r = c.post("/sessions", headers=auth, json={})
        check("start session", r.status_code == 201)
        session_id = r.json()["session_id"]

        r = c.get("/physiological/feature-contract")
        contract = set(r.json().get("features", []))
        check(
            "feature contract matches sample",
            contract == set(SAMPLE_FEATURES),
            ", ".join(sorted(contract)),
        )

        r = c.post(
            "/physiological/estimate",
            headers=auth,
            json={
                "session_id": session_id,
                "hr_value": SAMPLE_FEATURES["mean_hr"],
                "gsr_value": SAMPLE_FEATURES["mean_scl"],
                "hrv_rmssd": SAMPLE_FEATURES["rmssd"],
                "hrv_sdnn": SAMPLE_FEATURES["sdnn"],
                "features": SAMPLE_FEATURES,
            },
        )
        check("POST physiological reading", r.status_code == 200, r.text[:120])
        est = r.json()
        check(
            "estimate has stress state",
            est.get("stress_state") in {"calm", "stressed", "amused"},
            f"{est.get('stress_state')} ({est.get('confidence')})",
        )

        r = c.get("/dashboard", headers=auth)
        check("GET /dashboard", r.status_code == 200)
        dash = r.json()
        check("dashboard has data", dash.get("has_data") is True)

        r = c.post(
            "/chat",
            headers=auth,
            json={"session_id": session_id, "message": "I feel a bit tense today."},
        )
        check("chat turn", r.status_code == 200, r.text[:100])
        chat = r.json()
        check(
            "chat reply is a real reply, not an error",
            bool(chat.get("reply")) and chat.get("flagged") is False,
            chat.get("reply", "")[:80],
        )

        r = c.post("/auth/logout", headers=auth, json={"refresh_token": refresh})
        check("logout", r.status_code == 200)

        r = c.get("/auth/me", headers=auth)
        check("revoked access token gets 401", r.status_code == 401)
        r = c.post("/auth/refresh", json={"refresh_token": refresh})
        check("revoked refresh token gets 401", r.status_code == 401)

    print(f"\nSmoke: all {passed} checks passed against {BASE}")


if __name__ == "__main__":
    main()
