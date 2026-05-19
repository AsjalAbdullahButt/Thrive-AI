"""
Thrive-AI — ML Training Pipeline
Single-file script: LOSO cross-validation + final Random Forest + CNN-LSTM.
Run from project root:  python ml/train.py
"""
from __future__ import annotations

import json
import logging
import warnings
from datetime import datetime, timezone
from pathlib import Path

import joblib
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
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
from sklearn.model_selection import LeaveOneGroupOut
from sklearn.preprocessing import StandardScaler

warnings.filterwarnings("ignore")

# ── Constants ─────────────────────────────────────────────────────────────────

FEATURE_COLS: list[str] = [
    "mean_hr",
    "rmssd",
    "sdnn",
    "pnn50",
    "lf_power",
    "hf_power",
    "lf_hf_ratio",
    "mean_scl",
    "scr_peak_count",
    "mean_scr_amplitude",
]

LABEL_MAP: dict[int, str] = {0: "Low Stress", 1: "Moderate Stress", 2: "High Stress"}

RF_PARAMS: dict = {
    "n_estimators" : 100,
    "max_depth"    : 10,
    "class_weight" : "balanced",
    "random_state" : 42,
    "n_jobs"       : -1,
}

# ── Logging ───────────────────────────────────────────────────────────────────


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


# ── Structure check ───────────────────────────────────────────────────────────


def verify_structure(root: Path) -> None:
    """Raise FileNotFoundError if any required path is missing under root."""
    required = [
        root / "data" / "raw" / "wesad_raw" / "WESAD.csv",
        root / "ml" / "models",
        root / "ml" / "plots",
        root / "ml" / "reports",
    ]
    for p in required:
        if not p.exists():
            raise FileNotFoundError(f"Required path missing: {p}")


# ── Data loading ──────────────────────────────────────────────────────────────


def load_and_validate(path: Path, log: logging.Logger) -> pd.DataFrame:
    """Read WESAD.csv, validate schema, warn on nulls, return cleaned DataFrame."""
    df = pd.read_csv(path)

    required_cols = set(FEATURE_COLS + ["label", "subject"])
    missing = required_cols - set(df.columns)
    if missing:
        raise ValueError(f"Dataset missing columns: {sorted(missing)}")

    # Remove duplicate header rows and non-numeric data
    log.info("Cleaning data: removing duplicate headers and non-numeric rows...")
    initial_rows = len(df)
    
    # Remove rows where 'subject' column contains the string 'subject' (header rows)
    df = df[df['subject'] != 'subject']
    
    # Convert feature columns to numeric, coercing errors to NaN
    for col in FEATURE_COLS:
        df[col] = pd.to_numeric(df[col], errors='coerce')
    
    # Convert label to numeric, coercing errors to NaN
    df['label'] = pd.to_numeric(df['label'], errors='coerce')
    
    removed = initial_rows - len(df)
    if removed > 0:
        log.warning("Removed %d problematic rows (headers/non-numeric data).", removed)
    
    # Remove any rows with NaN in required columns
    null_count = df[list(required_cols)].isnull().sum().sum()
    if null_count > 0:
        log.warning("Found %d null values — dropping affected rows.", null_count)
        df = df.dropna(subset=list(required_cols))

    # Zero-variance features: warn instead of crashing
    for col in FEATURE_COLS:
        if df[col].std() == 0:
            log.warning("Feature '%s' has zero variance across all rows.", col)

    log.info(
        "Dataset: %d rows | %d subjects | label counts: %s",
        len(df),
        df["subject"].nunique(),
        dict(df["label"].value_counts().sort_index()),
    )
    return df


# ── LOSO cross-validation ─────────────────────────────────────────────────────


def run_loso(
    X: np.ndarray,
    y: np.ndarray,
    groups: np.ndarray,
    log: logging.Logger,
) -> list[dict]:
    """Run Leave-One-Subject-Out CV; return per-fold result dicts."""
    logo = LeaveOneGroupOut()
    fold_results: list[dict] = []
    unique_subjects = [g for g in sorted(set(groups))]

    for fold_idx, (train_idx, test_idx) in enumerate(logo.split(X, y, groups)):
        subject = groups[test_idx[0]]

        X_train, X_test = X[train_idx], X[test_idx]
        y_train, y_test = y[train_idx], y[test_idx]

        scaler = StandardScaler()
        X_train_s = scaler.fit_transform(X_train)
        X_test_s = scaler.transform(X_test)

        clf = RandomForestClassifier(**RF_PARAMS)
        clf.fit(X_train_s, y_train)
        y_pred = clf.predict(X_test_s)

        acc = float(accuracy_score(y_test, y_pred))
        f1 = float(f1_score(y_test, y_pred, average="macro", zero_division=0))

        log.info(
            "Fold %02d | Subject %-4s | Accuracy: %.3f | Macro-F1: %.3f",
            fold_idx + 1,
            subject,
            acc,
            f1,
        )
        fold_results.append(
            {
                "fold": fold_idx + 1,
                "subject": str(subject),
                "accuracy": acc,
                "macro_f1": f1,
                "y_test": y_test.tolist(),
                "y_pred": y_pred.tolist(),
            }
        )
    return fold_results


# ── LOSO summary ──────────────────────────────────────────────────────────────


def summarise_loso(fold_results: list[dict], log: logging.Logger) -> dict:
    """Compute mean/std of accuracy and macro-F1 across LOSO folds."""
    accs = [f["accuracy"] for f in fold_results]
    f1s = [f["macro_f1"] for f in fold_results]
    summary = {
        "mean_accuracy": float(np.mean(accs)),
        "std_accuracy": float(np.std(accs)),
        "mean_macro_f1": float(np.mean(f1s)),
        "std_macro_f1": float(np.std(f1s)),
    }
    sep = "=" * 50
    log.info(sep)
    log.info("LOSO SUMMARY")
    log.info(
        "  Mean Accuracy : %.3f ± %.3f",
        summary["mean_accuracy"],
        summary["std_accuracy"],
    )
    log.info(
        "  Mean Macro F1 : %.3f ± %.3f",
        summary["mean_macro_f1"],
        summary["std_macro_f1"],
    )
    log.info(sep)
    return summary


# ── Final model ───────────────────────────────────────────────────────────────


def train_final_model(
    X: np.ndarray, y: np.ndarray, log: logging.Logger
) -> tuple[RandomForestClassifier, StandardScaler]:
    """Fit scaler + Random Forest on the full dataset; return both."""
    scaler = StandardScaler()
    X_s = scaler.fit_transform(X)
    clf = RandomForestClassifier(**RF_PARAMS)
    clf.fit(X_s, y)
    train_acc = accuracy_score(y, clf.predict(X_s))
    log.info("Final RF training accuracy (sanity): %.4f (expected ~1.0)", train_acc)
    return clf, scaler


# ── Plots ─────────────────────────────────────────────────────────────────────


def generate_plots(
    fold_results: list[dict],
    final_model: RandomForestClassifier,
    root: Path,
    log: logging.Logger,
) -> None:
    """Produce and save 3 PNG plots to ml/plots/."""
    plots_dir = root / "ml" / "plots"
    plots_dir.mkdir(parents=True, exist_ok=True)

    plt.style.use("seaborn-v0_8-whitegrid")

    # ── Plot 1: Aggregated LOSO Confusion Matrix ──────────────────────────────
    y_true_all: list[int] = []
    y_pred_all: list[int] = []
    for fr in fold_results:
        y_true_all.extend(fr["y_test"])
        y_pred_all.extend(fr["y_pred"])

    cm = confusion_matrix(y_true_all, y_pred_all, labels=[0, 1, 2])
    fig, ax = plt.subplots(figsize=(7, 6))
    disp = ConfusionMatrixDisplay(
        confusion_matrix=cm,
        display_labels=[LABEL_MAP[i] for i in [0, 1, 2]],
    )
    disp.plot(ax=ax, colorbar=True, cmap="Blues")
    ax.set_title("Aggregated LOSO Confusion Matrix")
    fig.tight_layout()
    fig.savefig(plots_dir / "confusion_matrix.png", dpi=150)
    plt.close(fig)
    log.info("Saved confusion_matrix.png")

    # ── Plot 2: Feature Importance ────────────────────────────────────────────
    feature_names = FEATURE_COLS
    importances = final_model.feature_importances_
    sorted_pairs = sorted(zip(feature_names, importances), key=lambda x: x[1])
    feats = [p[0] for p in sorted_pairs]
    vals = [p[1] for p in sorted_pairs]

    fig, ax = plt.subplots(figsize=(9, 5))
    ax.barh(feats, vals, color="steelblue")
    ax.set_title("Feature Importance — Random Forest")
    ax.set_xlabel("Importance Score")
    fig.tight_layout()
    fig.savefig(plots_dir / "feature_importance.png", dpi=150)
    plt.close(fig)
    log.info("Saved feature_importance.png")

    # ── Plot 3: Per-Subject Accuracy ──────────────────────────────────────────
    subjects = [fr["subject"] for fr in fold_results]
    accs = [fr["accuracy"] for fr in fold_results]
    mean_acc = float(np.mean(accs))

    fig, ax = plt.subplots(figsize=(10, 5))
    ax.bar(subjects, accs, color="steelblue")
    ax.axhline(mean_acc, color="red", linestyle="--", label=f"Mean: {mean_acc:.3f}")
    ax.set_title("Per-Subject Accuracy (LOSO)")
    ax.set_xlabel("Subject")
    ax.set_ylabel("Accuracy")
    ax.set_ylim(0, 1.05)
    ax.legend()
    fig.tight_layout()
    fig.savefig(plots_dir / "per_subject_accuracy.png", dpi=150)
    plt.close(fig)
    log.info("Saved per_subject_accuracy.png")


# ── Report ────────────────────────────────────────────────────────────────────


def generate_report(
    fold_results: list[dict],
    loso_summary: dict,
    feat_imp: dict,
    df: pd.DataFrame,
    root: Path,
    log: logging.Logger,
) -> None:
    """Write plain-text evaluation report to ml/reports/evaluation_report.txt."""
    reports_dir = root / "ml" / "reports"
    reports_dir.mkdir(parents=True, exist_ok=True)
    rpt = reports_dir / "evaluation_report.txt"

    y_true_all: list[int] = []
    y_pred_all: list[int] = []
    for fr in fold_results:
        y_true_all.extend(fr["y_test"])
        y_pred_all.extend(fr["y_pred"])

    cls_rpt = classification_report(
        y_true_all,
        y_pred_all,
        target_names=[LABEL_MAP[i] for i in [0, 1, 2]],
        zero_division=0,
    )

    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
    lines: list[str] = []
    a = lines.append

    a("THRIVE-AI | STRESS DETECTION MODEL — EVALUATION REPORT")
    a(f"Generated: {now}")
    a("=" * 55)
    a("")
    a("MODEL CONFIGURATION")
    a(f"  Model          : Random Forest Classifier")
    a(f"  n_estimators   : {RF_PARAMS['n_estimators']}")
    a(f"  max_depth      : {RF_PARAMS['max_depth']}")
    a(f"  class_weight   : {RF_PARAMS['class_weight']}")
    a(f"  random_state   : {RF_PARAMS['random_state']}")
    a(f"  Validation     : Leave-One-Subject-Out (LOSO)")
    a("")
    a("DATASET")
    a(f"  File           : WESAD.csv")
    a(f"  Total samples  : {len(df)}")
    a(f"  Subjects       : {df['subject'].nunique()}")
    a(f"  Labels         : 0=Low Stress, 1=Moderate Stress, 2=High Stress")
    a("")
    a("LOSO CROSS-VALIDATION RESULTS")
    a(f"  Mean Accuracy  : {loso_summary['mean_accuracy']:.3f} ± {loso_summary['std_accuracy']:.3f}")
    a(f"  Mean Macro F1  : {loso_summary['mean_macro_f1']:.3f} ± {loso_summary['std_macro_f1']:.3f}")
    a("")
    a("  Per-Subject Breakdown:")
    a(f"  {'Subject':<10} | {'Accuracy':>8} | {'Macro F1':>8}")
    a(f"  {'-'*10}-+-{'-'*8}-+-{'-'*8}")
    for fr in fold_results:
        a(f"  {fr['subject']:<10} | {fr['accuracy']:>8.3f} | {fr['macro_f1']:>8.3f}")
    a("")
    a("FEATURE IMPORTANCE (ranked)")
    for rank, (feat, imp) in enumerate(feat_imp.items(), 1):
        a(f"  {rank:2d}. {feat:<25} : {imp:.5f}")
    a("")
    a("CLASSIFICATION REPORT (aggregated across all folds)")
    a(cls_rpt)

    rpt.write_text("\n".join(lines), encoding="utf-8")
    log.info("Report written → %s", rpt)


# ── Save artefacts ────────────────────────────────────────────────────────────


def save_artefacts(
    model: RandomForestClassifier,
    scaler: StandardScaler,
    loso_summary: dict,
    fold_results: list[dict],
    feat_imp: dict,
    root: Path,
    log: logging.Logger,
) -> None:
    """Save rf_model.joblib, scaler.joblib, and metadata.json to ml/models/."""
    models_dir = root / "ml" / "models"
    models_dir.mkdir(parents=True, exist_ok=True)

    joblib.dump(model, models_dir / "rf_model.joblib")
    log.info("Saved → %s", models_dir / "rf_model.joblib")

    joblib.dump(scaler, models_dir / "scaler.joblib")
    log.info("Saved → %s", models_dir / "scaler.joblib")

    # Strip large arrays before serialising fold_results
    clean_folds = [
        {k: v for k, v in fr.items() if k not in ("y_test", "y_pred")}
        for fr in fold_results
    ]

    metadata = {
        "trained_at": datetime.now(timezone.utc).isoformat(),
        "model_type": "RandomForestClassifier",
        "hyperparameters": RF_PARAMS,
        "features": FEATURE_COLS,
        "label_map": {str(k): v for k, v in LABEL_MAP.items()},
        "loso_summary": loso_summary,
        "fold_results": clean_folds,
        "feature_importance": feat_imp,
    }
    meta_path = models_dir / "metadata.json"
    meta_path.write_text(json.dumps(metadata, indent=2), encoding="utf-8")
    log.info("Saved → %s", meta_path)


# ── Main ──────────────────────────────────────────────────────────────────────


def main() -> None:
    """Orchestrate the full training pipeline end-to-end."""
    root = Path(__file__).resolve().parent.parent
    log = setup_logging()

    verify_structure(root)

    df = load_and_validate(root / "data" / "raw" / "wesad_raw" / "WESAD.csv", log)

    X = df[FEATURE_COLS].values
    y = df["label"].values
    groups = df["subject"].values

    fold_results = run_loso(X, y, groups, log)
    loso_summary = summarise_loso(fold_results, log)

    final_model, final_scaler = train_final_model(X, y, log)

    feat_imp = dict(
        sorted(
            zip(FEATURE_COLS, final_model.feature_importances_),
            key=lambda x: x[1],
            reverse=True,
        )
    )

    generate_plots(fold_results, final_model, root, log)
    generate_report(fold_results, loso_summary, feat_imp, df, root, log)
    save_artefacts(final_model, final_scaler, loso_summary, fold_results, feat_imp, root, log)

    log.info("All done. Check ml/models/, ml/plots/, ml/reports/")


if __name__ == "__main__":
    main()