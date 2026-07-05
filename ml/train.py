"""
Thrive-AI — ML Training Pipeline (reproduces the deployed model.joblib bundle).

Single-file, self-contained script. Run from the project root:

    python ml/train.py                    # -> ml/models/model.joblib
    python ml/train.py --out /tmp/m.joblib --no-plots   # verification run

GROUND TRUTH (hard rule #5): the deployed artifact `ml/models/model.joblib` is
the source of truth for the feature set and label semantics. This script is
written to reproduce a bundle that is *schema-compatible* with it and, given the
same `data/raw/wesad_raw/WESAD_clean.csv`, the same evaluation numbers.

The WESAD 3-class problem is baseline / stress / amusement (NOT Low/Moderate/High).
The model uses exactly 8 features. Both facts are guarded by
`backend/tests/test_model_contract.py` — if you change either, that test fails.

Methodology (matches ml/reports/evaluation-report-V2.txt):
  * 8 physiological features, per-subject z-scoring for personalization.
  * HEADLINE metrics = LOSO (Leave-One-Subject-Out) — the honest, subject-level
    generalization estimate. SKF (StratifiedKFold, window-level) is optimistic
    and reported alongside for context only.
  * Cold-start "raw" numbers = no per-user baseline (StandardScaler on raw
    features) — what a brand-new user sees before calibration.
  * The final saved estimator is fit on per-subject z-scored data, then a
    StandardScaler, then the RandomForest (see `preprocessing` in the bundle).
"""
from __future__ import annotations

import argparse
import json
import logging
import warnings
from datetime import datetime, timezone
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import (
    ConfusionMatrixDisplay,
    accuracy_score,
    classification_report,
    confusion_matrix,
    f1_score,
)
from sklearn.model_selection import LeaveOneGroupOut, StratifiedKFold  # noqa: E402
from sklearn.preprocessing import StandardScaler  # noqa: E402

warnings.filterwarnings("ignore")

# ── Contract constants (single source below the artifact itself) ───────────────
# Order is significant and MUST match the deployed bundle's `features` list.
FEATURE_COLS: list[str] = [
    "mean_hr",
    "rmssd",
    "sdnn",
    "pnn50",
    "hf_power",
    "mean_scl",
    "scr_peak_count",
    "mean_scr_amplitude",
]

# WESAD 3-class semantics. NOT Low/Moderate/High.
LABEL_MAP: dict[int, str] = {0: "baseline", 1: "stress", 2: "amusement"}
STRESS_CLASS = 1  # the positive class for the binary stress-vs-rest framing

# Reported hyperparameters (exactly these keys land in the bundle).
RF_PARAMS: dict = {
    "n_estimators": 200,
    "max_depth": 10,
    "min_samples_leaf": 2,
    "class_weight": "balanced",
    "random_state": 42,
}

SEED = 42
N_SPLITS_SKF = 5


# ── Logging ────────────────────────────────────────────────────────────────────


def setup_logging() -> logging.Logger:
    """Configure and return the thrive-ai logger (HH:MM:SS | LEVEL | msg)."""
    logger = logging.getLogger("thrive-ai")
    if not logger.handlers:
        handler = logging.StreamHandler()
        fmt = logging.Formatter(
            "%(asctime)s | %(levelname)s | %(message)s", datefmt="%H:%M:%S"
        )
        handler.setFormatter(fmt)
        logger.addHandler(handler)
    logger.setLevel(logging.INFO)
    return logger


# ── Data loading ───────────────────────────────────────────────────────────────


def default_data_path(root: Path) -> Path:
    """Prefer the cleaned WESAD windows; fall back to the raw export."""
    clean = root / "data" / "raw" / "wesad_raw" / "WESAD_clean.csv"
    raw = root / "data" / "raw" / "wesad_raw" / "WESAD.csv"
    return clean if clean.exists() else raw


def load_and_validate(path: Path, log: logging.Logger) -> pd.DataFrame:
    """Read the WESAD windows CSV, validate schema, coerce numerics, return it."""
    if not path.exists():
        raise FileNotFoundError(f"Dataset not found: {path}")
    df = pd.read_csv(path)

    required = set(FEATURE_COLS + ["label", "subject"])
    missing = required - set(df.columns)
    if missing:
        raise ValueError(f"Dataset missing columns: {sorted(missing)}")

    # Drop any stray header rows, coerce features + label to numeric.
    initial = len(df)
    df = df[df["subject"] != "subject"].copy()
    for col in FEATURE_COLS:
        df[col] = pd.to_numeric(df[col], errors="coerce")
    df["label"] = pd.to_numeric(df["label"], errors="coerce")
    df = df.dropna(subset=list(required))
    df["label"] = df["label"].astype(int)

    removed = initial - len(df)
    if removed:
        log.warning("Dropped %d non-numeric / header rows.", removed)

    for col in FEATURE_COLS:
        if df[col].std(ddof=0) == 0:
            log.warning("Feature '%s' has zero variance.", col)

    log.info(
        "Dataset: %d windows | %d subjects | label counts: %s",
        len(df),
        df["subject"].nunique(),
        {LABEL_MAP.get(k, k): int(v) for k, v in df["label"].value_counts().sort_index().items()},
    )
    return df


# ── Personalization ─────────────────────────────────────────────────────────────


def per_subject_zscore(df: pd.DataFrame, cols: list[str]) -> np.ndarray:
    """Z-score each feature within each subject's own windows (personalization).

    Uses the sample std (ddof=1, pandas default). This is a *within-subject*
    transform, so it introduces no cross-subject leakage in LOSO. Zero-variance
    features for a subject are left centered (divide-by-1).
    """
    out = df[cols].astype(float).copy()
    for _, idx in df.groupby("subject").groups.items():
        block = out.loc[idx]
        mu = block.mean()
        sd = block.std(ddof=1).replace(0.0, 1.0)
        out.loc[idx] = (block - mu) / sd
    return out.values


# ── Cross-validation helpers ─────────────────────────────────────────────────────


def _eval_folds(
    X: np.ndarray,
    y: np.ndarray,
    splits,
) -> dict:
    """Fit scaler+RF per fold, collect predictions, return metric block."""
    y_true_all: list[int] = []
    y_pred_all: list[int] = []
    fold_accs: list[float] = []
    for train_idx, test_idx in splits:
        scaler = StandardScaler().fit(X[train_idx])
        clf = RandomForestClassifier(**RF_PARAMS)
        clf.fit(scaler.transform(X[train_idx]), y[train_idx])
        y_pred = clf.predict(scaler.transform(X[test_idx]))
        y_true_all.extend(y[test_idx].tolist())
        y_pred_all.extend(y_pred.tolist())
        fold_accs.append(float(accuracy_score(y[test_idx], y_pred)))

    return {
        "acc": float(accuracy_score(y_true_all, y_pred_all)),
        "macro_f1": float(f1_score(y_true_all, y_pred_all, average="macro", zero_division=0)),
        "mean_fold_acc": float(np.mean(fold_accs)),
        "std_fold_acc": float(np.std(fold_accs)),
        "_y_true": y_true_all,
        "_y_pred": y_pred_all,
    }


def _loso_splits(X, y, groups):
    return list(LeaveOneGroupOut().split(X, y, groups))


def _skf_splits(X, y):
    skf = StratifiedKFold(n_splits=N_SPLITS_SKF, shuffle=True, random_state=SEED)
    return list(skf.split(X, y))


def evaluate(df: pd.DataFrame, log: logging.Logger) -> dict:
    """Produce the full metric suite that ships in the bundle."""
    y3 = df["label"].values.astype(int)
    y_bin = (y3 == STRESS_CLASS).astype(int)
    groups = df["subject"].values
    X_raw = df[FEATURE_COLS].astype(float).values
    X_pers = per_subject_zscore(df, FEATURE_COLS)

    loso_pers = _loso_splits(X_pers, y3, groups)
    loso_raw = _loso_splits(X_raw, y3, groups)
    skf_pers3 = _skf_splits(X_pers, y3)
    skf_persb = _skf_splits(X_pers, y_bin)

    metrics = {
        "loso_3class_personalized": _eval_folds(X_pers, y3, loso_pers),
        "loso_binary_personalized": _eval_folds(X_pers, y_bin, loso_pers),
        "skf_3class_personalized": _eval_folds(X_pers, y3, skf_pers3),
        "skf_binary_personalized": _eval_folds(X_pers, y_bin, skf_persb),
        "loso_3class_coldstart_raw": _eval_folds(X_raw, y3, loso_raw),
        "loso_binary_coldstart_raw": _eval_folds(X_raw, y_bin, loso_raw),
    }

    n = len(y3)
    metrics["majority_baseline"] = {
        "3class": float(np.max(np.bincount(y3)) / n),
        "binary": float(np.max(np.bincount(y_bin)) / n),
    }

    for name, m in metrics.items():
        if name == "majority_baseline":
            continue
        log.info(
            "%-28s acc=%.3f macroF1=%.3f (fold %.3f±%.3f)",
            name, m["acc"], m["macro_f1"], m["mean_fold_acc"], m["std_fold_acc"],
        )
    log.info(
        "majority_baseline            3class=%.3f binary=%.3f",
        metrics["majority_baseline"]["3class"], metrics["majority_baseline"]["binary"],
    )
    return metrics


# ── Final estimator ──────────────────────────────────────────────────────────────


def train_final(df: pd.DataFrame, log: logging.Logger) -> tuple:
    """Fit the deployable scaler+RF on per-subject z-scored full data."""
    X = per_subject_zscore(df, FEATURE_COLS)
    y = df["label"].values.astype(int)
    scaler = StandardScaler().fit(X)
    clf = RandomForestClassifier(**RF_PARAMS).fit(scaler.transform(X), y)
    train_acc = accuracy_score(y, clf.predict(scaler.transform(X)))
    log.info("Final RF fit on %d windows | train acc=%.4f", len(df), train_acc)
    return clf, scaler


# ── Plots ────────────────────────────────────────────────────────────────────────


def generate_plots(metrics: dict, model, root: Path, log: logging.Logger) -> None:
    try:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
    except ModuleNotFoundError:
        log.warning("matplotlib not installed — skipping plots (use --no-plots to silence).")
        return

    plots_dir = root / "ml" / "plots"
    plots_dir.mkdir(parents=True, exist_ok=True)
    try:
        plt.style.use("seaborn-v0_8-whitegrid")
    except OSError:
        pass

    m = metrics["loso_3class_personalized"]
    cm = confusion_matrix(m["_y_true"], m["_y_pred"], labels=[0, 1, 2])
    fig, ax = plt.subplots(figsize=(7, 6))
    ConfusionMatrixDisplay(cm, display_labels=[LABEL_MAP[i] for i in (0, 1, 2)]).plot(
        ax=ax, colorbar=True, cmap="Blues"
    )
    ax.set_title("LOSO Confusion Matrix (3-class, personalized)")
    fig.tight_layout()
    fig.savefig(plots_dir / "confusion_matrix.png", dpi=150)
    plt.close(fig)

    importances = model.feature_importances_
    pairs = sorted(zip(FEATURE_COLS, importances), key=lambda x: x[1])
    fig, ax = plt.subplots(figsize=(9, 5))
    ax.barh([p[0] for p in pairs], [p[1] for p in pairs], color="steelblue")
    ax.set_title("Feature Importance — Random Forest")
    ax.set_xlabel("Importance")
    fig.tight_layout()
    fig.savefig(plots_dir / "feature_importance.png", dpi=150)
    plt.close(fig)
    log.info("Saved plots -> %s", plots_dir)


# ── Report ───────────────────────────────────────────────────────────────────────


def generate_report(df: pd.DataFrame, metrics: dict, feat_imp: dict, root: Path, log) -> None:
    reports_dir = root / "ml" / "reports"
    reports_dir.mkdir(parents=True, exist_ok=True)
    rpt = reports_dir / "evaluation-report-V2.txt"

    m3 = metrics["loso_3class_personalized"]
    mb = metrics["loso_binary_personalized"]
    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
    counts = df["label"].value_counts().sort_index()
    cm3 = confusion_matrix(m3["_y_true"], m3["_y_pred"], labels=[0, 1, 2]).tolist()
    cmb = confusion_matrix(mb["_y_true"], mb["_y_pred"], labels=[0, 1]).tolist()

    lines = [
        "THRIVE-AI | HONEST EVALUATION REPORT (WESAD_clean.csv)",
        f"Generated: {now} UTC",
        "=" * 64,
        f"DATASET: {len(df)} windows | {df['subject'].nunique()} subjects | {len(FEATURE_COLS)} features",
        f"  3-class counts: baseline={counts.get(0,0)} stress={counts.get(1,0)} amusement={counts.get(2,0)}",
        f"  Majority-class baseline -> 3-class {metrics['majority_baseline']['3class']:.3f} "
        f"| binary {metrics['majority_baseline']['binary']:.3f}",
        "",
        f"MODEL: RandomForest(n_estimators={RF_PARAMS['n_estimators']}, max_depth={RF_PARAMS['max_depth']}, "
        f"min_samples_leaf={RF_PARAMS['min_samples_leaf']},",
        f"       class_weight='{RF_PARAMS['class_weight']}', random_state={RF_PARAMS['random_state']}) "
        "+ per-subject z-scoring",
        "Scaling/normalization fit inside each fold's train split (no leakage).",
        "",
        "HEADLINE = LOSO (Leave-One-Subject-Out). SKF = StratifiedKFold(5) WINDOW-LEVEL (optimistic).",
        "",
        "3-CLASS:",
        f"  LOSO  : acc={m3['acc']:.3f}  macroF1={m3['macro_f1']:.3f}  "
        f"(cold-start raw acc={metrics['loso_3class_coldstart_raw']['acc']:.3f})",
        f"  SKF   : acc={metrics['skf_3class_personalized']['acc']:.3f}  "
        f"macroF1={metrics['skf_3class_personalized']['macro_f1']:.3f}  [optimistic]",
        f"  LOSO confusion (rows=true 0,1,2): {cm3}",
        "",
        "BINARY stress-vs-rest:",
        f"  LOSO  : acc={mb['acc']:.3f}  macroF1={mb['macro_f1']:.3f}  "
        f"(cold-start raw acc={metrics['loso_binary_coldstart_raw']['acc']:.3f})",
        f"  SKF   : acc={metrics['skf_binary_personalized']['acc']:.3f}  "
        f"macroF1={metrics['skf_binary_personalized']['macro_f1']:.3f}  [optimistic]",
        f"  LOSO confusion (rows=true 0,1): {cmb}",
        "",
        "FEATURE IMPORTANCE (ranked):",
    ]
    for rank, (feat, imp) in enumerate(feat_imp.items(), 1):
        lines.append(f"  {rank:2d}. {feat:<22} : {imp:.5f}")
    lines.append("")
    lines.append("NOTE: Binary 'accuracy' ~ the majority baseline; judge by macro-F1 / stress recall.")

    rpt.write_text("\n".join(lines), encoding="utf-8")
    log.info("Report -> %s", rpt)


# ── Save bundle ──────────────────────────────────────────────────────────────────


def build_bundle(model, scaler, metrics: dict, feat_imp: dict) -> dict:
    """Assemble the self-describing bundle (same schema as the deployed artifact)."""
    clean_metrics = {
        k: {mk: mv for mk, mv in v.items() if not mk.startswith("_")}
        if isinstance(v, dict) and "acc" in v else v
        for k, v in metrics.items()
    }
    return {
        "model": model,
        "scaler": scaler,
        "features": list(FEATURE_COLS),
        "model_type": "RandomForestClassifier",
        "hyperparameters": dict(RF_PARAMS),
        "preprocessing": "per-subject z-score of all 8 features (personalization), then StandardScaler",
        "calibration_note": (
            "Per-subject z-scoring needs a per-user baseline: mean & std of each "
            "feature over that user's own windows, computed at inference. Without "
            "per-user calibration use the cold-start RAW numbers "
            f"(3-class LOSO ~{clean_metrics['loso_3class_coldstart_raw']['acc']*100:.1f}%, "
            f"binary LOSO ~{clean_metrics['loso_binary_coldstart_raw']['acc']*100:.1f}%)."
        ),
        "task": "3-class (0=baseline,1=stress,2=amusement)",
        "label_map": {str(k): v for k, v in LABEL_MAP.items()},
        "feature_importance": feat_imp,
        "loso_3class_personalized": clean_metrics["loso_3class_personalized"],
        "loso_binary_personalized": clean_metrics["loso_binary_personalized"],
        "skf_3class_personalized": clean_metrics["skf_3class_personalized"],
        "skf_binary_personalized": clean_metrics["skf_binary_personalized"],
        "loso_3class_coldstart_raw": clean_metrics["loso_3class_coldstart_raw"],
        "loso_binary_coldstart_raw": clean_metrics["loso_binary_coldstart_raw"],
        "majority_baseline": clean_metrics["majority_baseline"],
        "trained_at": datetime.now(timezone.utc).isoformat(),
    }


# ── Main ─────────────────────────────────────────────────────────────────────────


def parse_args() -> argparse.Namespace:
    root = Path(__file__).resolve().parent.parent
    p = argparse.ArgumentParser(description="Train/reproduce the Thrive-AI stress model bundle.")
    p.add_argument("--data", type=Path, default=None, help="WESAD windows CSV (defaults to WESAD_clean.csv).")
    p.add_argument("--out", type=Path, default=root / "ml" / "models" / "model.joblib",
                   help="Output bundle path.")
    p.add_argument("--no-plots", action="store_true", help="Skip PNG plot generation.")
    p.add_argument("--no-report", action="store_true", help="Skip the text report.")
    return p.parse_args()


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    log = setup_logging()
    args = parse_args()

    data_path = args.data or default_data_path(root)
    df = load_and_validate(data_path, log)

    metrics = evaluate(df, log)
    model, scaler = train_final(df, log)
    feat_imp = dict(
        sorted(zip(FEATURE_COLS, (float(i) for i in model.feature_importances_)),
               key=lambda x: x[1], reverse=True)
    )

    if not args.no_plots:
        generate_plots(metrics, model, root, log)
    if not args.no_report:
        generate_report(df, metrics, feat_imp, root, log)

    bundle = build_bundle(model, scaler, metrics, feat_imp)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump(bundle, args.out)
    log.info("Saved bundle -> %s", args.out)
    log.info("Done. features=%d labels=%s", len(FEATURE_COLS), LABEL_MAP)


if __name__ == "__main__":
    main()
