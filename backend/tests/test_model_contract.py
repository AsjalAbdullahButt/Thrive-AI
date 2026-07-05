"""Model artifact contract test (Phase 1).

Guards against train/serve drift: the deployed `ml/models/model.joblib` bundle
MUST expose exactly the feature set and label semantics that `ml_service`,
`config.STRESS_STATE_MAP`, and `ml/train.py` are written against.

This is the single automated source of truth for:
  * 8 features, in a fixed order,
  * WESAD 3-class labels {0: baseline, 1: stress, 2: amusement},
  * the estimator agreeing with the bundle (n_features_in_ == 8, classes [0,1,2]).

If `ml/train.py` or the retrained artifact ever diverges (e.g. re-adds
lf_power / lf_hf_ratio, or reverts to Low/Moderate/High), this test fails.
"""
from __future__ import annotations

import warnings

import joblib
import pytest

from app.config import get_settings

EXPECTED_FEATURES = [
    "mean_hr",
    "rmssd",
    "sdnn",
    "pnn50",
    "hf_power",
    "mean_scl",
    "scr_peak_count",
    "mean_scr_amplitude",
]
EXPECTED_LABEL_MAP = {0: "baseline", 1: "stress", 2: "amusement"}


@pytest.fixture(scope="module")
def bundle():
    path = get_settings().model_path_resolved
    if not path.exists():
        pytest.skip(f"model artifact not present at {path}")
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")  # sklearn InconsistentVersionWarning
        return joblib.load(path)


def test_bundle_is_dict_with_model(bundle):
    assert isinstance(bundle, dict), "bundle must be a dict"
    assert "model" in bundle and "scaler" in bundle and "features" in bundle


def test_label_map_is_wesad_3class(bundle):
    label_map = {int(k): v for k, v in bundle["label_map"].items()}
    assert label_map == EXPECTED_LABEL_MAP


def test_feature_contract(bundle):
    features = list(bundle["features"])
    assert len(features) == 8
    assert features == EXPECTED_FEATURES


def test_estimator_agrees_with_bundle(bundle):
    model = bundle["model"]
    assert int(model.n_features_in_) == 8
    assert [int(c) for c in model.classes_] == [0, 1, 2]
    assert len(bundle["features"]) == int(model.n_features_in_)


def test_no_legacy_features(bundle):
    """The deployed model must NOT use the stale 10-feature set."""
    features = set(bundle["features"])
    assert "lf_power" not in features
    assert "lf_hf_ratio" not in features


def test_config_state_map_keys_match_labels(bundle):
    """config.STRESS_STATE_MAP must be keyed by the artifact's raw labels."""
    labels = {v.lower() for v in bundle["label_map"].values()}
    state_map = get_settings().stress_state_map
    assert labels <= set(state_map.keys())
