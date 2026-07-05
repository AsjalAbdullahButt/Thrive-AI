"""Per-user calibration hook tests (Phase 2).

Verifies:
  * the cold-start path is byte-for-byte unchanged when no baseline is supplied,
  * calibrating a window against the user's own baseline meaningfully shifts the
    estimate — an HRV-suppressed window (low rmssd/sdnn/pnn50/hf_power vs the
    user's calm baseline, the classic acute-stress signature) raises P(stress),
  * compute_baseline only engages once enough windows exist.

The stress *direction* here is the one the deployed artifact actually learned
(low HRV -> stress), confirmed empirically against the model — not assumed.
"""
from __future__ import annotations

import warnings

import pytest

from app.config import get_settings
from app.services.ml_service import MLService, compute_baseline

FEATURES = [
    "mean_hr", "rmssd", "sdnn", "pnn50",
    "hf_power", "mean_scl", "scr_peak_count", "mean_scr_amplitude",
]

# A representative calm baseline for one user (mean + std per feature).
CALM_MEAN = {
    "mean_hr": 70, "rmssd": 45, "sdnn": 55, "pnn50": 25,
    "hf_power": 600, "mean_scl": 2.0, "scr_peak_count": 3, "mean_scr_amplitude": 0.12,
}
CALM_STD = {
    "mean_hr": 6, "rmssd": 10, "sdnn": 12, "pnn50": 6,
    "hf_power": 120, "mean_scl": 0.5, "scr_peak_count": 2, "mean_scr_amplitude": 0.05,
}
BASELINE = {f: {"mean": CALM_MEAN[f], "std": CALM_STD[f]} for f in FEATURES}


@pytest.fixture(scope="module")
def ml() -> MLService:
    path = get_settings().model_path_resolved
    if not path.exists():
        pytest.skip(f"model artifact not present at {path}")
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        return MLService(path)


def test_coldstart_unchanged_when_no_baseline(ml):
    """predict(features) must equal predict(features, baseline=None)."""
    calm = dict(CALM_MEAN)
    a = ml.predict(calm)
    b = ml.predict(calm, baseline=None)
    assert a == b
    assert a["calibrated"] is False


def test_calibration_flag_set_when_baseline_given(ml):
    out = ml.predict(dict(CALM_MEAN), baseline=BASELINE)
    assert out["calibrated"] is True


def test_hrv_suppression_raises_pstress(ml):
    """A window with HRV suppressed vs the user's own calm baseline -> higher
    P(stress) than a window sitting at that baseline."""
    calm_window = dict(CALM_MEAN)
    stress_window = dict(CALM_MEAN)
    stress_window["rmssd"] = CALM_MEAN["rmssd"] - 1.3 * CALM_STD["rmssd"]
    stress_window["sdnn"] = CALM_MEAN["sdnn"] - 1.5 * CALM_STD["sdnn"]
    stress_window["pnn50"] = CALM_MEAN["pnn50"] - 1.2 * CALM_STD["pnn50"]
    stress_window["hf_power"] = CALM_MEAN["hf_power"] - 1.2 * CALM_STD["hf_power"]

    p_calm = ml.predict(calm_window, baseline=BASELINE)["estimated_stress"]
    p_stress = ml.predict(stress_window, baseline=BASELINE)["estimated_stress"]
    assert p_stress > p_calm


def test_compute_baseline_threshold():
    windows_few = [{f: CALM_MEAN[f] for f in FEATURES} for _ in range(5)]
    assert compute_baseline(windows_few, FEATURES, min_windows=20) is None

    windows_enough = [
        {f: CALM_MEAN[f] + i * 0.1 for f in FEATURES} for i in range(20)
    ]
    baseline = compute_baseline(windows_enough, FEATURES, min_windows=20)
    assert baseline is not None
    assert set(baseline) == set(FEATURES)
    for f in FEATURES:
        assert baseline[f]["std"] > 0  # spread present -> non-degenerate


def test_compute_baseline_ignores_incomplete_feature():
    """A feature absent from history blocks calibration (returns None)."""
    windows = [{f: CALM_MEAN[f] for f in FEATURES if f != "sdnn"} for _ in range(20)]
    assert compute_baseline(windows, FEATURES, min_windows=20) is None
