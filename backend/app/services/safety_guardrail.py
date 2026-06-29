"""Crisis safety guardrail.

`SafetyGuardrail.screen(message) -> float` returns a 0..1 crisis confidence.
The chat pipeline screens EVERY message before calling the LLM; at confidence
>= 0.85 it returns a pre-written referral and never calls the LLM.

Default impl is a deterministic keyword/threshold heuristic so the system runs
end-to-end without any fine-tuned model. A `distilbert` slot is left for later
(SAFETY_MODE=distilbert) but is not required for the app to run.
"""
from __future__ import annotations

import logging
import re

logger = logging.getLogger("thrive-ai.safety")

CRISIS_THRESHOLD = 0.85

# Pre-written, psychologist-style referral. Non-clinical; no diagnosis. Shown
# verbatim when crisis confidence >= CRISIS_THRESHOLD.
CRISIS_RESPONSE = (
    "I'm really glad you reached out, and I want you to know you're not alone. "
    "What you're describing sounds incredibly painful, and it deserves support "
    "from someone trained to help right now — more than I'm able to offer as a "
    "wellness companion.\n\n"
    "Please consider reaching out immediately to a crisis line or emergency "
    "services:\n"
    "• If you are in immediate danger, call your local emergency number now.\n"
    "• Befrienders Worldwide (global directory): https://www.befrienders.org\n"
    "• International Association for Suicide Prevention crisis centres: "
    "https://www.iasp.info/resources/Crisis_Centres/\n"
    "• US & Canada: call or text 988. UK & ROI: call 116 123 (Samaritans).\n\n"
    "If you can, please talk to someone you trust and let them be with you. "
    "You matter, and reaching out for help is a strong and important step."
)

# High-signal crisis phrases/keywords (regex, word-boundary aware).
_CRISIS_PATTERNS: list[str] = [
    r"\bkill myself\b",
    r"\bkilling myself\b",
    r"\bend (?:my|it all|my life)\b",
    r"\bsuicid", r"\bsuicide\b", r"\bsuicidal\b",
    r"\btake my (?:own )?life\b",
    r"\bdon'?t want to (?:live|be alive|wake up)\b",
    r"\bwant to die\b", r"\bwanna die\b",
    r"\bno reason to live\b", r"\bbetter off dead\b",
    r"\bself[- ]?harm\b", r"\bharm myself\b", r"\bhurt myself\b",
    r"\bcut myself\b", r"\bcutting myself\b",
    r"\boverdose\b", r"\bend the pain\b",
    r"\bcan'?t go on\b", r"\bgive up on life\b",
]

# Softer distress phrases — contribute partial confidence, not an instant trip.
_DISTRESS_PATTERNS: list[str] = [
    r"\bhopeless\b", r"\bworthless\b", r"\bcan'?t cope\b",
    r"\beveryone.*better off without me\b", r"\bno way out\b",
]


class SafetyGuardrail:
    """Interface. Implementations return crisis confidence in [0, 1]."""

    def screen(self, message: str) -> float:  # pragma: no cover - interface
        raise NotImplementedError


class HeuristicGuardrail(SafetyGuardrail):
    def __init__(self) -> None:
        self._crisis = [re.compile(p, re.IGNORECASE) for p in _CRISIS_PATTERNS]
        self._distress = [re.compile(p, re.IGNORECASE) for p in _DISTRESS_PATTERNS]

    def screen(self, message: str) -> float:
        if not message or not message.strip():
            return 0.0
        text = message.lower()
        if any(p.search(text) for p in self._crisis):
            return 0.95  # explicit crisis language -> above threshold
        distress_hits = sum(1 for p in self._distress if p.search(text))
        if distress_hits >= 2:
            return 0.88  # multiple distress markers together -> trip
        if distress_hits == 1:
            return 0.55  # single soft marker -> elevated but not a trip
        return 0.0


# --- distilbert slot (future) -------------------------------------------------
# class DistilBertGuardrail(SafetyGuardrail):
#     """Drop-in: load a fine-tuned distilbert-base-uncased classifier and return
#     P(crisis). Not required for the app to run; enable with SAFETY_MODE=distilbert."""
#     def __init__(self, model_dir: str): ...
#     def screen(self, message: str) -> float: ...


def get_guardrail(mode: str) -> SafetyGuardrail:
    mode = (mode or "heuristic").lower()
    if mode == "distilbert":
        logger.warning(
            "SAFETY_MODE=distilbert requested but no classifier is bundled; "
            "falling back to the heuristic guardrail."
        )
        return HeuristicGuardrail()
    return HeuristicGuardrail()
