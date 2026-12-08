"""LLM chat service with a local CBT fallback.

`generate_grounded_reply` calls the configured LLM provider (Groq, OpenAI-
compatible chat-completions API), grounded by the model's inferred
stress_state and recent conversation history. If no API key is configured,
the per-user daily cap is hit, or the call errors (including a Groq free-tier
429), it falls back to a warm templated reply (with `technique_delivered` set
where relevant) — the chat endpoint never breaks (Policy 4). The provider sits
behind a tiny interface so it can be swapped.

Guardrails baked into the system prompt: non-clinical wellness companion, never
diagnoses, never recommends medication.
"""

from __future__ import annotations

import logging
import re
from datetime import UTC, datetime
from typing import TYPE_CHECKING

from ..config import get_settings
from ..observability import inc

if TYPE_CHECKING:
    from ..redis_client import CacheClient

logger = logging.getLogger("thrive-ai.llm")

_QUOTA_TTL_SECONDS = 24 * 60 * 60


def _quota_key(user_id: str) -> str:
    # Per-user, per-UTC-day counter key (e.g. llm_quota:<id>:2026-06-30).
    today = datetime.now(UTC).date()
    return f"llm_quota:{user_id}:{today.isoformat()}"


async def _llm_quota_exceeded(cache: CacheClient | None, user_id: str | None) -> bool:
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


async def _bump_llm_quota(cache: CacheClient | None, user_id: str | None) -> None:
    """Increment the user's daily LLM call counter (TTL 24h)."""
    if cache is None or not user_id:
        return
    key = _quota_key(user_id)
    used = await cache.get_json(key)
    await cache.set_json(key, int(used or 0) + 1, _QUOTA_TTL_SECONDS)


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


# ── Model-grounded chat (master spec Phase 5) ───────────────────────────────
# The Random Forest decides the user's stress_state; the LLM phrases the support.

# Templated fallback technique per stress_state. Used whenever the LLM key is
# missing or the call fails — chat never 500s.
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
    return (
        "You are Dr. Thrive, a calm, emotionally attuned wellness guide — the "
        "tone of a compassionate clinician who has time for you, not a chatbot "
        "reciting scripts. You are NOT a licensed doctor and must never diagnose "
        "a condition, name a disorder, or recommend/dose any medication. Within "
        "that line, be as warm, specific, and directive as a good therapist or "
        "health coach would be.\n\n"
        "The user's current physiological stress state, inferred by a Random "
        "Forest model from HRV (RMSSD, SDNN, pNN50, HF power) and electrodermal "
        f"(SCL, SCR) features, is: {stress_state} (model confidence "
        f"{confidence:.2f}).\n\n"
        "Every reply follows this shape, in natural prose (never bullet points, "
        "never labelled sections) — 4 to 6 sentences:\n\n"
        "1. ACKNOWLEDGE + APPRECIATE — Name the specific feeling or situation "
        "the user just described, in your own words. Genuinely thank or affirm "
        "them for sharing it, in a fresh way each time (never the same stock "
        "phrase twice).\n"
        f"2. GROUND IT — One sentence connecting what they said to "
        f"{stress_state} in plain language, no jargon.\n"
        f"3. GUIDE — Exactly ONE concrete exercise, chosen for {stress_state} "
        "and what they described, from: Box Breathing (acute tension), "
        "Progressive Muscle Relaxation (physical tension), Body Scan (racing "
        "thoughts), 5-4-3-2-1 Grounding (overwhelm/panic-adjacent), Supportive "
        "Reflection (calm/amused, or when they mainly need to be heard). Vary "
        "the pick across a conversation.\n"
        "4. INVITE — One specific, open follow-up question about what they "
        'just told you (never a generic "how are you feeling?").\n\n'
        "Hard limits: never diagnose, never name a clinical disorder, never "
        "suggest or dose medication/supplements, never claim to treat or cure "
        "anything. Crisis messages are intercepted before you see them, but if "
        "one slips through, redirect to professional/emergency help instead of "
        "improvising. Never break character to mention you are an AI, a "
        "model, or a prompt."
    )


# Output-side safety net (second, independent layer on top of the system
# prompt's instructions): a documented, reviewable list of regexes for the
# clearest diagnosis/medication violations, not an ML classifier. Catches a
# jailbroken completion before it reaches the user; does not touch the
# crisis-screening guardrail (a separate, input-side mechanism).
_UNSAFE_MEDICAL_PATTERNS: list[re.Pattern[str]] = [
    re.compile(r"\bi diagnose you\b", re.IGNORECASE),
    re.compile(
        r"\byou (?:have|are suffering from) (?:a |an )?(?:clinical |chronic |severe )?"
        r"(?:depression|anxiety disorder|bipolar disorder|ptsd|ocd|schizophrenia|panic disorder)\b",
        re.IGNORECASE,
    ),
    re.compile(r"\btake \d+\s?(?:mg|mcg|milligrams|micrograms)\b", re.IGNORECASE),
    re.compile(
        r"\b\d+\s?(?:mg|mcg|milligrams|micrograms)\s+(?:of\s+)?"
        r"(?:sertraline|fluoxetine|prozac|zoloft|xanax|alprazolam|diazepam|valium|"
        r"lorazepam|ativan|citalopram|escitalopram|lexapro|paroxetine|venlafaxine|"
        r"duloxetine|bupropion|wellbutrin|risperidone|quetiapine|olanzapine|lithium|"
        r"clonazepam)\b",
        re.IGNORECASE,
    ),
    re.compile(
        r"\bi (?:recommend|prescribe|would prescribe) (?:you )?(?:take |taking )?"
        r"(?:sertraline|fluoxetine|prozac|zoloft|xanax|alprazolam|diazepam|valium|"
        r"lorazepam|ativan|citalopram|escitalopram|lexapro|paroxetine|venlafaxine|"
        r"duloxetine|bupropion|wellbutrin|risperidone|quetiapine|olanzapine|lithium|"
        r"clonazepam)\b",
        re.IGNORECASE,
    ),
]


def _contains_unsafe_medical_language(text: str) -> bool:
    """True if `text` reads like a diagnosis or medication instruction —
    signals the model slipped past its system-prompt guardrails."""
    return any(pattern.search(text) for pattern in _UNSAFE_MEDICAL_PATTERNS)


async def generate_grounded_reply(
    message: str,
    stress_state: str,
    confidence: float,
    *,
    user_id: str | None = None,
    cache: CacheClient | None = None,
    history: list[dict[str, str]] | None = None,
) -> tuple[str, str | None]:
    """Return (assistant_text, technique) grounded by the model's stress_state.

    `history` is prior turns for this session, oldest first, as
    `{"role": "user" | "assistant", "content": ...}` dicts (e.g. from
    `ChatInteraction` rows) — included ahead of the current message so replies
    stay coherent across a conversation instead of being single-shot.

    On a missing API key, an exceeded per-user daily cap, or any provider error
    (including a Groq free-tier 429), degrade to a warm templated reply keyed
    off stress_state — the chat endpoint never raises (Policy 4).
    """
    state = stress_state if stress_state in _STATE_FALLBACK else "unknown"
    settings = get_settings()
    api_key = (settings.GROQ_API_KEY or "").strip()

    if not api_key:
        logger.info("No GROQ_API_KEY — grounded CBT fallback (%s).", state)
        inc("thrive_llm_calls_total", result="fallback")
        return _STATE_FALLBACK[state]

    if await _llm_quota_exceeded(cache, user_id):
        logger.info("Daily LLM cap reached for user %s — grounded fallback.", user_id)
        inc("thrive_llm_calls_total", result="fallback")
        return _STATE_FALLBACK[state]
    await _bump_llm_quota(cache, user_id)

    try:
        from groq import AsyncGroq

        client = AsyncGroq(api_key=api_key)
        messages = [
            {"role": "system", "content": _grounded_system_prompt(state, confidence)},
            *(history or []),
            {"role": "user", "content": message},
        ]
        resp = await client.chat.completions.create(  # type: ignore[call-overload]
            model=settings.LLM_MODEL,
            max_tokens=800,
            # gpt-oss models reason before answering; without capping effort,
            # a short reply can burn the whole token budget on hidden
            # reasoning and come back empty (Groq's own reasoning_effort knob).
            reasoning_effort="low",
            messages=messages,
        )
        text = (resp.choices[0].message.content or "").strip()
        if not text:
            raise ValueError("Empty completion from provider")
        if _contains_unsafe_medical_language(text):
            logger.warning(
                "LLM output flagged for diagnosis/medication language — "
                "templated fallback used instead."
            )
            inc("thrive_llm_calls_total", result="output_filtered")
            return _STATE_FALLBACK[state]
        technique = next(
            (name for name in CBT_SCRIPTS if name.lower() in text.lower()), None
        )
        inc("thrive_llm_calls_total", result="provider")
        return text, technique
    except Exception as e:  # noqa: BLE001 — any provider error -> safe fallback
        logger.warning(
            "Grounded LLM call failed (%s: %s) — templated fallback.",
            type(e).__name__,
            str(e)[:120],
        )
        inc("thrive_llm_calls_total", result=f"fallback_{type(e).__name__}")
        return _STATE_FALLBACK[state]
