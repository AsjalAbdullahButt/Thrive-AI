"""Dashboard/session insight business logic (Phase 7).

Pure, rule-based functions computed from real readings — never canned.
"""
from __future__ import annotations

from app.services.insights import build_insight, mood_tag_for, wellness_score_for


def test_mood_tag_bands():
    assert mood_tag_for(None) is None
    assert mood_tag_for(0.10) == "Calm"
    assert mood_tag_for(0.50) == "Tense"
    assert mood_tag_for(0.90) == "Stressed"


def test_wellness_score_is_inverse_of_stress_and_clamped():
    assert wellness_score_for(None) is None
    assert wellness_score_for(0.0) == 100
    assert wellness_score_for(1.0) == 0
    assert wellness_score_for(0.25) == 75


def test_build_insight_empty_is_onboarding():
    msg = build_insight([], None)
    assert "No readings yet" in msg


def test_build_insight_high_category_prioritized():
    msg = build_insight([0.3, 0.4], "High")
    assert "elevated stress" in msg.lower()


def test_build_insight_downward_trend():
    # Recent half clearly lower than the earlier half.
    msg = build_insight([0.8, 0.8, 0.2, 0.2], None)
    assert "downward" in msg.lower()


def test_build_insight_upward_trend():
    msg = build_insight([0.2, 0.2, 0.8, 0.8], None)
    assert "crept up" in msg.lower()


def test_build_insight_low_category_steady():
    msg = build_insight([0.2], "Low")
    assert "calm" in msg.lower()
