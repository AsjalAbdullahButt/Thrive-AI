"""LLM chat service with a local CBT fallback.

`generate_reply` calls the configured LLM provider (Anthropic). If no API key is
configured, or the call errors, it falls back to the local CBT wellness-script
library and STILL returns a valid response with `technique_delivered` set — the
chat endpoint never breaks (Policy 4). The provider sits behind a tiny interface
so it can be swapped.

Guardrails baked into the system prompt: non-clinical wellness companion, never
diagnoses, never recommends medication.
"""
from __future__ import annotations

import logging
from datetime import datetime, timezone

from ..config import get_settings

logger = logging.getLogger("thrive-ai.llm")

_QUOTA_TTL_SECONDS = 24 * 60 * 60


def _quota_key(user_id: str) -> str:
    # Per-user, per-UTC-day counter key (e.g. llm_quota:<id>:2026-06-30).
    today = datetime.now(timezone.utc).date()
    return f"llm_quota:{user_id}:{today.isoformat()}"


async def _llm_quota_exceeded(cache, user_id: str | None) -> bool:
    """True if the user has hit the daily LLM cap (flaw #11). Best-effort: no
    cache or no user_id => not limited. Uses the existing CacheClient (Redis or
    in-process); the get-then-set increment is non-atomic, which is acceptable
    for an FYP cost guard (a tiny over-count under heavy concurrency is fine)."""
    if cache is None or not user_id:
        return False
    cap = get_settings().LLM_DAILY_CAP
    if cap <= 0:
        return False
    used = await cache.get_json(_quota_key(user_id))
    return int(used or 0) >= cap


async def _bump_llm_quota(cache, user_id: str | None) -> None:
    """Increment the user's daily LLM call counter (TTL 24h)."""
    if cache is None or not user_id:
        return
    key = _quota_key(user_id)
    used = await cache.get_json(key)
    await cache.set_json(key, int(used or 0) + 1, _QUOTA_TTL_SECONDS)

NON_CLINICAL_DISCLAIMER = (
    "You are Thrive, a supportive, non-clinical mental-wellness companion. You "
    "use CBT-inspired, evidence-based self-help techniques (reframing, grounding, "
    "paced breathing, progressive muscle relaxation). You are NOT a doctor or "
    "therapist: you never diagnose conditions, never recommend or discuss "
    "medication, and you gently encourage professional help for anything "
    "clinical. Keep replies warm, concise (2-5 sentences), and practical."
)

# Local CBT wellness-script library — used as the fallback and as the source of
# `technique_delivered`. These are real, standard self-help techniques.
CBT_SCRIPTS: dict[str, str] = {
    "Box Breathing": (
        "Let's try box breathing together to settle your nervous system. Breathe "
        "in through your nose for 4 counts, hold for 4, exhale slowly for 4, and "
        "hold again for 4. Repeat that cycle four times, letting your shoulders "
        "drop on each exhale. Notice how your body feels a little steadier after."
    ),
    "Progressive Muscle Relaxation": (
        "Progressive muscle relaxation can help release the tension you're "
        "carrying. Starting at your feet, tense the muscles tightly for 5 seconds, "
        "then let go completely and notice the wave of release. Move slowly upward "
        "— calves, thighs, hands, shoulders, jaw — one group at a time."
    ),
    "Body Scan": (
        "A short body scan can help you reconnect with the present. Close your "
        "eyes and bring gentle attention from the top of your head down to your "
        "toes, simply noticing any sensations without judging them. Wherever you "
        "find tightness, breathe into it and let it soften."
    ),
    "5-4-3-2-1 Grounding": (
        "When thoughts feel overwhelming, grounding can bring you back. Name 5 "
        "things you can see, 4 you can feel, 3 you can hear, 2 you can smell, and "
        "1 you can taste. Take it slowly — this anchors you in the here and now."
    ),
    "Supportive Reflection": (
        "Thank you for sharing that with me. It makes sense to feel this way given "
        "what you're navigating. What's one small, kind thing you could do for "
        "yourself in the next hour? I'm here to think it through with you."
    ),
}


def _fallback(stress_context: dict | None) -> tuple[str, str]:
    """Choose a CBT technique based on current stress level."""
    estimated = 0.0
    if stress_context:
        estimated = float(stress_context.get("estimated_stress") or 0.0)
    if estimated >= 0.66:
        technique = "Box Breathing"
    elif estimated >= 0.34:
        technique = "Progressive Muscle Relaxation"
    elif estimated > 0.0:
        technique = "5-4-3-2-1 Grounding"
    else:
        technique = "Supportive Reflection"
    return CBT_SCRIPTS[technique], technique


def _build_system_prompt(stress_context: dict | None) -> str:
    ctx = ""
    if stress_context:
        cat = stress_context.get("stress_category")
        est = stress_context.get("estimated_stress")
        if cat is not None and est is not None:
            ctx = (
                f"\n\nThe user's most recent measured stress level is {cat} "
                f"(estimated {float(est):.2f} on a 0-1 scale). Tailor your tone and "
                f"technique to this."
            )
    return NON_CLINICAL_DISCLAIMER + ctx


# ── Model-grounded chat (master spec Phase 5) ───────────────────────────────
# The Random Forest decides the user's stress_state; the LLM phrases the support.

# Tone guidance + a templated fallback technique per stress_state. The fallback
# is used whenever the LLM key is missing or the call fails — chat never 500s.
_STATE_GUIDANCE: dict[str, str] = {
    "calm": (
        "calm: affirm and reinforce healthy habits, keep it light and encouraging."
    ),
    "amused": (
        "amused/positive arousal: match the positive energy, encourage savoring it."
    ),
    "stressed": (
        "stressed: lead with grounding and validation, offer ONE concrete "
        "non-clinical technique (e.g. paced breathing), keep replies short and warm."
    ),
    "unknown": (
        "unknown: be supportive and ask a gentle check-in question."
    ),
}

_STATE_FALLBACK: dict[str, tuple[str, str | None]] = {
    "calm": (
        "You sound steady right now, which is great to hear. Whatever you're doing "
        "to stay grounded is working — maybe take a moment to notice it so you can "
        "come back to it later. What's been going well for you today?",
        None,
    ),
    "amused": (
        "I love that lighter energy! Moments like this are worth savoring — let "
        "yourself enjoy it fully. What's bringing the good vibes right now?",
        None,
    ),
    "stressed": (
        "I hear you, and it makes sense to feel this way. Let's steady things with "
        "one slow round of paced breathing: breathe in for 4, hold for 4, out for 6. "
        "I'm right here with you — what's weighing on you most right now?",
        "Paced Breathing",
    ),
    "unknown": (
        "Thanks for reaching out. I'd love to understand how you're doing right now — "
        "how are you feeling in this moment?",
        None,
    ),
}


def _grounded_system_prompt(stress_state: str, confidence: float) -> str:
    guidance = _STATE_GUIDANCE.get(stress_state, _STATE_GUIDANCE["unknown"])
    return (
        "You are Thrive-AI's wellness companion. You provide NON-MEDICAL, "
        "supportive stress-awareness guidance. You never diagnose, prescribe, or "
        "claim to treat conditions.\n\n"
        "The user's current physiological stress state, inferred by our Random "
        "Forest model from HRV (RMSSD, SDNN, pNN50, HF power) and electrodermal "
        f"(SCL, SCR) features, is: {stress_state} (model confidence "
        f"{confidence:.2f}).\n\n"
        "Adapt your tone and suggestions to this state:\n"
        f"- {guidance}\n\n"
        "Stay concise (2-4 sentences), warm, and practical. If the user raises "
        "self-harm, crisis, or medical emergencies, do not advise — direct them to "
        "professional help. (Crisis is handled upstream; if reached, still respond "
        "safely.)"
    )


async def generate_grounded_reply(
    message: str,
    stress_state: str,
    confidence: float,
    *,
    user_id: str | None = None,
    cache=None,
) -> tuple[str, str | None]:
    """Return (assistant_text, technique) grounded by the model's stress_state.

    On a missing API key, an exceeded per-user daily cap, or any provider error,
    degrade to a warm templated reply keyed off stress_state — the chat endpoint
    never raises (Policy 4).
    """
    state = stress_state if stress_state in _STATE_FALLBACK else "unknown"
    settings = get_settings()
    api_key = (settings.ANTHROPIC_API_KEY or "").strip()

    if not api_key:
        logger.info("No ANTHROPIC_API_KEY — grounded CBT fallback (%s).", state)
        return _STATE_FALLBACK[state]

    if await _llm_quota_exceeded(cache, user_id):
        logger.info("Daily LLM cap reached for user %s — grounded fallback.", user_id)
        return _STATE_FALLBACK[state]
    await _bump_llm_quota(cache, user_id)

    try:
        from anthropic import AsyncAnthropic

        client = AsyncAnthropic(api_key=api_key)
        resp = await client.messages.create(
            model=settings.LLM_MODEL,
            max_tokens=400,
            system=_grounded_system_prompt(state, confidence),
            messages=[{"role": "user", "content": message}],
        )
        text = "".join(
            block.text for block in resp.content if getattr(block, "type", "") == "text"
        ).strip()
        if not text:
            raise ValueError("Empty completion from provider")
        technique = next(
            (name for name in CBT_SCRIPTS if name.lower() in text.lower()), None
        )
        return text, technique
    except Exception as e:  # noqa: BLE001 — any provider error -> safe fallback
        logger.warning(
            "Grounded LLM call failed (%s: %s) — templated fallback.",
            type(e).__name__,
            str(e)[:120],
        )
        return _STATE_FALLBACK[state]


async def generate_reply(
    message: str,
    stress_context: dict | None = None,
    *,
    user_id: str | None = None,
    cache=None,
) -> tuple[str, str | None]:
    """Return (assistant_text, technique_delivered).

    technique_delivered is a CBT technique name when one was offered (always set
    on the fallback path; None when a free-form LLM reply was returned). A missing
    key, an exceeded per-user daily cap, or any provider error degrades to the
    local CBT library (Policy 4).
    """
    settings = get_settings()
    api_key = (settings.ANTHROPIC_API_KEY or "").strip()

    if not api_key:
        logger.info("No ANTHROPIC_API_KEY set — using local CBT fallback.")
        return _fallback(stress_context)

    if await _llm_quota_exceeded(cache, user_id):
        logger.info("Daily LLM cap reached for user %s — CBT fallback.", user_id)
        return _fallback(stress_context)
    await _bump_llm_quota(cache, user_id)

    try:
        from anthropic import AsyncAnthropic

        client = AsyncAnthropic(api_key=api_key)
        resp = await client.messages.create(
            model=settings.LLM_MODEL,
            max_tokens=400,
            system=_build_system_prompt(stress_context),
            messages=[{"role": "user", "content": message}],
        )
        text = "".join(
            block.text for block in resp.content if getattr(block, "type", "") == "text"
        ).strip()
        if not text:
            raise ValueError("Empty completion from provider")
        # Detect whether the model offered a known technique (best-effort).
        technique = next(
            (name for name in CBT_SCRIPTS if name.lower() in text.lower()), None
        )
        return text, technique
    except Exception as e:  # noqa: BLE001 — any provider error → safe fallback
        logger.warning(
            "LLM call failed (%s: %s) — falling back to CBT library.",
            type(e).__name__,
            str(e)[:120],
        )
        return _fallback(stress_context)
