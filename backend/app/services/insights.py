"""Derived, rule-based metrics for sessions and the dashboard.

All values here are *computed* from real stored readings — never canned. When
there's no data, callers return explicit empty states rather than fabricating.
"""

from __future__ import annotations


def mood_tag_for(estimated_stress: float | None) -> str | None:
    if estimated_stress is None:
        return None
    if estimated_stress < 0.34:
        return "Calm"
    if estimated_stress < 0.66:
        return "Tense"
    return "Stressed"


def wellness_score_for(avg_stress: float | None) -> int | None:
    """0-100 wellness score = 100 * (1 - avg_stress), clamped. Higher = calmer."""
    if avg_stress is None:
        return None
    return max(0, min(100, round(100 * (1 - avg_stress))))


def build_insight(
    weekly_avgs: list[float],
    latest_category: str | None,
) -> str:
    """Rule-based insight string from the recent trend + latest reading.

    `weekly_avgs` is the per-day average stress for days that HAVE data, oldest
    first. Empty -> onboarding message.
    """
    if not weekly_avgs:
        return (
            "No readings yet. Start a wellness session to begin tracking your "
            "stress trends and unlock personalized insights."
        )

    if latest_category == "High":
        return (
            "Your most recent reading shows elevated stress. A short breathing "
            "exercise right now could help bring it down."
        )

    if len(weekly_avgs) >= 2:
        midpoint = len(weekly_avgs) // 2
        earlier = weekly_avgs[:midpoint] or weekly_avgs[:1]
        recent = weekly_avgs[midpoint:]
        earlier_avg = sum(earlier) / len(earlier)
        recent_avg = sum(recent) / len(recent)
        if recent_avg < earlier_avg - 0.05:
            return (
                "Your stress has been trending downward over the past week — "
                "whatever you're doing is working, keep it up."
            )
        if recent_avg > earlier_avg + 0.05:
            return (
                "Your stress has crept up over the past few days. Consider a "
                "calming session or a short walk to reset."
            )

    if latest_category == "Low":
        return "You're in a calm, balanced state. A great time to build healthy habits."
    return "Your stress levels have been steady. Keep checking in to stay on track."
