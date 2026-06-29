"""ML inference service.

Loads the canonical, self-describing model bundle ONCE and exposes `predict`.
The feature order, class labels, and which class means "stress" are all read
from the serialized artifact at load time — never hardcoded (hard rule #4).

The bundle (ml/models/model.joblib) is a dict:
    model       : fitted RandomForestClassifier (8 features, classes [0,1,2])
    scaler      : fitted StandardScaler
    features    : ordered feature-name list
    label_map   : {"0":"baseline","1":"stress","2":"amusement"}
    ...metrics...

Stress mapping (confirmed product decision):
    estimated_stress = P(class == 'stress')          -> 0..1 scalar
    stress_category  = Low (<0.34) / Moderate (<0.66) / High (>=0.66)
The raw 3-class probabilities are also returned for transparency.

Calibration note (from the artifact): peak accuracy needs per-subject z-scoring
(a per-user baseline computed at inference). Without it we use the documented
cold-start path: apply the bundle's StandardScaler to the raw feature vector.
A per-user calibration hook is marked below for future work.
"""
from __future__ import annotations

import logging
import time
import warnings
from pathlib import Path

import joblib
import numpy as np

logger = logging.getLogger("thrive-ai.ml")

# Category thresholds on estimated_stress (P(stress)). Documented + consistent.
CAT_MODERATE = 0.34
CAT_HIGH = 0.66


def categorize(estimated_stress: float) -> str:
    if estimated_stress < CAT_MODERATE:
        return "Low"
    if estimated_stress < CAT_HIGH:
        return "Moderate"
    return "High"


class MLService:
    def __init__(self, model_path: str | Path):
        model_path = Path(model_path)
        if not model_path.exists():
            raise FileNotFoundError(f"Model artifact not found: {model_path}")

        t0 = time.perf_counter()
        with warnings.catch_warnings():
            # The artifact was pickled with sklearn 1.8.0; loading under a newer
            # minor version raises InconsistentVersionWarning. The RF unpickles
            # and predicts correctly — we surface it as an INFO note, not noise.
            warnings.simplefilter("ignore")
            bundle = joblib.load(model_path)

        if not isinstance(bundle, dict) or "model" not in bundle:
            raise ValueError(
                f"Unexpected artifact format at {model_path}: expected a dict "
                f"bundle with a 'model' key, got {type(bundle)!r}"
            )

        self.model = bundle["model"]
        self.scaler = bundle.get("scaler")
        # Feature order is read from the artifact, in order — never assumed.
        self.features: list[str] = list(bundle["features"])
        self.label_map: dict[int, str] = {
            int(k): v for k, v in bundle["label_map"].items()
        }
        self.classes_: list[int] = [int(c) for c in self.model.classes_]

        # Cross-check the artifact's declared features against the estimator.
        n_expected = int(getattr(self.model, "n_features_in_", len(self.features)))
        if n_expected != len(self.features):
            raise ValueError(
                f"Feature contract mismatch: model expects {n_expected} features "
                f"but bundle lists {len(self.features)}: {self.features}"
            )

        # Resolve which class index represents 'stress' (don't assume index 1).
        self.stress_class: int | None = None
        for cls, name in self.label_map.items():
            if "stress" in name.lower():
                self.stress_class = cls
                break
        if self.stress_class is None:
            raise RuntimeError(
                f"No 'stress' class found in label_map {self.label_map}; cannot "
                f"derive estimated_stress."
            )
        self._stress_pos = self.classes_.index(self.stress_class)

        dt = (time.perf_counter() - t0) * 1000
        logger.info(
            "MLService loaded in %.0f ms | features(order)=%s | classes=%s | "
            "stress_class=%d (%s) | model=%s",
            dt,
            self.features,
            {c: self.label_map[c] for c in self.classes_},
            self.stress_class,
            self.label_map[self.stress_class],
            type(self.model).__name__,
        )

    def predict(self, features: dict) -> dict:
        """Run inference on a single feature dict.

        Returns {estimated_stress, stress_category, probabilities}.
        Raises ValueError (fail loudly) if the input doesn't match the contract.
        """
        missing = [f for f in self.features if f not in features or features[f] is None]
        if missing:
            raise ValueError(
                f"Missing required feature(s) {missing}. Expected exactly: "
                f"{self.features}"
            )

        try:
            vector = np.array(
                [[float(features[f]) for f in self.features]], dtype=float
            )
        except (TypeError, ValueError) as e:
            raise ValueError(f"Non-numeric feature value: {e}") from e

        # FYP-2 hook: per-user calibration would z-score `vector` against the
        # user's own baseline (mean/std of their prior windows) before scaling.
        # Cold-start path: apply the bundle's StandardScaler to raw features.
        t0 = time.perf_counter()
        x = self.scaler.transform(vector) if self.scaler is not None else vector
        proba = self.model.predict_proba(x)[0]
        latency_ms = (time.perf_counter() - t0) * 1000

        probabilities = {
            self.label_map[c]: round(float(proba[i]), 4)
            for i, c in enumerate(self.classes_)
        }
        estimated_stress = round(float(proba[self._stress_pos]), 3)

        if latency_ms > 1000:  # well under the 5s budget; log if it ever creeps up
            logger.warning("Inference latency %.1f ms", latency_ms)

        return {
            "estimated_stress": estimated_stress,
            "stress_category": categorize(estimated_stress),
            "probabilities": probabilities,
        }


_singleton: MLService | None = None


def get_ml_service(model_path: str | Path | None = None) -> MLService:
    """Lazy module-level singleton (used by scripts and tests outside FastAPI)."""
    global _singleton
    if _singleton is None:
        if model_path is None:
            from ..config import get_settings

            model_path = get_settings().model_path_resolved
        _singleton = MLService(model_path)
    return _singleton
