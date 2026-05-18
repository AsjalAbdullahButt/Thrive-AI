"""
Thrive-AI | WESAD Streaming Preprocessor
=========================================
Processes WESAD .pkl files ONE AT A TIME to stay within disk limits.

Peak disk usage: ~1 GB (one pkl loaded at a time).
After each subject is processed, its pkl is DELETED from disk.
Final output: data/raw/WESAD.csv  (~300 KB, replaces the existing subset)

Usage
-----
  Place this script in your project root (same level as ml/, data/, etc.)
  Unzip ONE subject at a time into data/raw/wesad_raw/ OR
  unzip all subjects if you have ~15 GB temporarily, script still works.

  python wesad_preprocess.py

The script auto-discovers all SXX.pkl files under data/raw/wesad_raw/
and processes them in sorted order.

WESAD Dataset Citation
----------------------
Schmidt, P., Reiss, A., Duerichen, R., Marberger, C., & Van Laerhoven, K. (2018).
Introducing WESAD, a Multimodal Dataset for Wearable Stress and Affect Detection.
ICMI 2018. https://doi.org/10.1145/3242969.3242985
"""
from __future__ import annotations

import gc
import logging
import os
import pickle
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd
from scipy.signal import butter, filtfilt, welch

# ── Constants ──────────────────────────────────────────────────────────────────

# WESAD raw signal sampling rates
BVP_FS   = 64    # Hz — Blood Volume Pulse (wrist)
EDA_FS   = 4     # Hz — Electrodermal Activity (wrist)
LABEL_FS = 700   # Hz — Ground-truth labels

# Processing parameters (match Section 7.1.1 of Thrive-AI report)
WINDOW_SEC  = 30                      # window length in seconds
WINDOW_OVERLAP = 0.50                # 50% overlap — shift by 15 seconds
EDA_SAMPLES = int(WINDOW_SEC * EDA_FS)  # 120 samples per window at 4 Hz
EDA_STEP    = int(EDA_SAMPLES * (1 - WINDOW_OVERLAP))  # 60 samples (15 sec) step
BVP_SAMPLES = int(WINDOW_SEC * BVP_FS)  # 1920 samples per window at 64 Hz

# WESAD label remapping: 0=undefined, 1=baseline, 2=stress, 3=amusement, 4=meditation
VALID_LABELS = {1: 0, 2: 1, 3: 2}    # drop 0 and 4
LABEL_NAMES  = {0: "Baseline", 1: "Stress", 2: "Amusement"}

# HR physiological bounds for outlier rejection (Section 8.4)
HR_MIN_BPM = 40
HR_MAX_BPM = 200

# Feature columns — 10-dimensional vector (all 10 from the document)
FEATURE_COLS = [
    "mean_hr", "rmssd", "sdnn", "pnn50",
    "lf_power", "hf_power", "lf_hf_ratio",
    "mean_scl", "scr_peak_count", "mean_scr_amplitude",
]

# ── Logging ───────────────────────────────────────────────────────────────────


def setup_logging() -> logging.Logger:
    """Return configured thrive-ai logger."""
    log = logging.getLogger("thrive-ai-preprocess")
    if not log.handlers:
        h = logging.StreamHandler()
        h.setFormatter(logging.Formatter(
            "%(asctime)s | %(levelname)s | %(message)s", datefmt="%H:%M:%S"
        ))
        log.addHandler(h)
    log.setLevel(logging.INFO)
    return log


# ── Signal helpers ────────────────────────────────────────────────────────────


def butter_lowpass(data: np.ndarray, cutoff: float, fs: float, order: int = 4) -> np.ndarray:
    """Apply Butterworth low-pass filter."""
    nyq = fs / 2.0
    b, a = butter(order, cutoff / nyq, btype="low")
    return filtfilt(b, a, data, axis=0)


def butter_highpass(data: np.ndarray, cutoff: float, fs: float, order: int = 1) -> np.ndarray:
    """Apply Butterworth high-pass filter for GSR tonic drift removal (Section 8.4)."""
    nyq = fs / 2.0
    b, a = butter(order, cutoff / nyq, btype="high")
    return filtfilt(b, a, data, axis=0)


def downsample_bvp(bvp: np.ndarray, from_fs: int = 64, to_fs: int = 4) -> np.ndarray:
    """Downsample BVP from 64 Hz to 4 Hz via anti-aliasing filter + decimation."""
    factor = from_fs // to_fs
    filtered = butter_lowpass(bvp.ravel(), cutoff=2.0, fs=from_fs, order=4)
    return filtered[::factor]


def detect_peaks(signal: np.ndarray, min_distance: int = 4) -> np.ndarray:
    """Simple threshold peak detector for inter-beat interval extraction."""
    threshold = np.mean(signal) + 0.5 * np.std(signal)
    peaks = []
    last = -min_distance
    for i in range(1, len(signal) - 1):
        if signal[i] > threshold and signal[i] >= signal[i-1] and signal[i] >= signal[i+1]:
            if i - last >= min_distance:
                peaks.append(i)
                last = i
    return np.array(peaks)


def hrv_features(bvp_window: np.ndarray, fs: float = 4.0) -> dict:
    """Compute HRV time-domain and frequency-domain features from a BVP window."""
    peaks = detect_peaks(bvp_window)

    # Need at least 3 peaks for meaningful HRV
    if len(peaks) < 3:
        return {
            "mean_hr": np.nan,
            "rmssd": np.nan,
            "sdnn": np.nan,
            "pnn50": np.nan,
            "lf_power": np.nan,
            "hf_power": np.nan,
            "lf_hf_ratio": np.nan,
        }

    # Inter-beat intervals in seconds
    ibi = np.diff(peaks) / fs  # seconds between peaks

    # Outlier rejection: keep IBIs corresponding to HR between 40-200 bpm
    hr_per_ibi = 60.0 / ibi
    valid_mask = (hr_per_ibi >= HR_MIN_BPM) & (hr_per_ibi <= HR_MAX_BPM)
    ibi = ibi[valid_mask]

    if len(ibi) < 2:
        return {
            "mean_hr": np.nan,
            "rmssd": np.nan,
            "sdnn": np.nan,
            "pnn50": np.nan,
            "lf_power": np.nan,
            "hf_power": np.nan,
            "lf_hf_ratio": np.nan,
        }

    mean_hr    = float(np.mean(60.0 / ibi))
    rmssd      = float(np.sqrt(np.mean(np.diff(ibi) ** 2)) * 1000)   # ms
    sdnn       = float(np.std(ibi) * 1000)                            # ms
    successive = np.abs(np.diff(ibi)) * 1000
    pnn50      = float(np.sum(successive > 50) / len(successive)) if len(successive) > 0 else 0.0

    # Frequency domain via Welch's method (resampled to uniform grid at 4 Hz)
    # Use IBI as tachogram, interpolate to uniform 4 Hz
    try:
        times = np.cumsum(ibi)
        t_uniform = np.arange(0, times[-1], 1.0 / fs)
        ibi_uniform = np.interp(t_uniform, times, ibi)

        freqs, psd = welch(ibi_uniform, fs=fs, nperseg=min(len(ibi_uniform), 60))
        lf_mask = (freqs >= 0.04) & (freqs <= 0.15)
        hf_mask = (freqs >= 0.15) & (freqs <= 0.40)
        lf_power = float(np.trapz(psd[lf_mask], freqs[lf_mask])) if lf_mask.any() else 0.0
        hf_power = float(np.trapz(psd[hf_mask], freqs[hf_mask])) if hf_mask.any() else 0.0
        lf_hf    = lf_power / hf_power if hf_power > 1e-10 else 0.0
    except Exception:
        lf_power, hf_power, lf_hf = 0.0, 0.0, 0.0

    return {
        "mean_hr"     : mean_hr,
        "rmssd"       : rmssd,
        "sdnn"        : sdnn,
        "pnn50"       : pnn50,
        "lf_power"    : lf_power,
        "hf_power"    : hf_power,
        "lf_hf_ratio" : lf_hf,
    }


def eda_features(eda_window: np.ndarray, fs: float = 4.0) -> dict:
    """Compute GSR/EDA features: Mean SCL, SCR peak count, Mean SCR amplitude."""
    # Tonic drift removal via high-pass filter (cutoff 0.05 Hz, Section 8.4)
    if len(eda_window) < 10:
        return {"mean_scl": np.nan, "scr_peak_count": np.nan, "mean_scr_amplitude": np.nan}

    mean_scl = float(np.mean(eda_window))

    try:
        phasic = butter_highpass(eda_window.astype(float), cutoff=0.05, fs=fs, order=1)
    except Exception:
        phasic = eda_window.astype(float) - mean_scl

    # SCR peak detection: threshold = 0.02 µS
    scr_threshold = 0.02
    peaks = []
    for i in range(1, len(phasic) - 1):
        if (phasic[i] > scr_threshold and
                phasic[i] >= phasic[i - 1] and
                phasic[i] >= phasic[i + 1]):
            peaks.append(phasic[i])

    scr_peak_count     = float(len(peaks))
    mean_scr_amplitude = float(np.mean(peaks)) if peaks else 0.0

    return {
        "mean_scl"          : mean_scl,
        "scr_peak_count"    : scr_peak_count,
        "mean_scr_amplitude": mean_scr_amplitude,
    }


def align_label_to_window(labels_700hz: np.ndarray, window_start_sample_4hz: int,
                           window_len_4hz: int) -> int:
    """
    Return the majority label for a 30-second window.
    Labels are at 700 Hz; window position is given in 4 Hz samples.
    Convert 4 Hz position to 700 Hz and take majority vote.
    Returns -1 if majority label is invalid (0=undefined or 4=meditation).
    """
    start_700 = int(window_start_sample_4hz / EDA_FS * LABEL_FS)
    end_700   = int((window_start_sample_4hz + window_len_4hz) / EDA_FS * LABEL_FS)
    end_700   = min(end_700, len(labels_700hz))
    if start_700 >= end_700:
        return -1
    window_labels = labels_700hz[start_700:end_700]
    values, counts = np.unique(window_labels, return_counts=True)
    majority = int(values[np.argmax(counts)])
    return VALID_LABELS.get(majority, -1)


# ── Per-subject processor ─────────────────────────────────────────────────────


def process_subject(pkl_path: Path, log: logging.Logger, delete_after: bool = True) -> list[dict]:
    """
    Load one WESAD pkl, extract all valid 30-second windows, compute 10 features.
    Optionally delete the pkl after processing to free disk space.
    Returns list of feature row dicts.
    """
    subject_id = pkl_path.stem   # e.g. "S4"
    log.info("Processing %s (%s) ...", subject_id, pkl_path)

    try:
        with open(pkl_path, "rb") as f:
            data = pickle.load(f, encoding="latin1")
    except Exception as e:
        log.error("Failed to load %s: %s", pkl_path, e)
        return []

    try:
        bvp_raw = data["signal"]["wrist"]["BVP"].ravel().astype(float)
        eda_raw = data["signal"]["wrist"]["EDA"].ravel().astype(float)
        labels  = data["label"].ravel().astype(int)
    except KeyError as e:
        log.error("Missing expected key in %s: %s", subject_id, e)
        return []

    # Step 1: Downsample BVP from 64 Hz to 4 Hz
    bvp_4hz = downsample_bvp(bvp_raw, from_fs=BVP_FS, to_fs=EDA_FS)

    # Align lengths — use the shorter of the two signals
    min_len = min(len(bvp_4hz), len(eda_raw))
    bvp_4hz = bvp_4hz[:min_len]
    eda_raw  = eda_raw[:min_len]

    rows: list[dict] = []
    # With 50% overlap: step by EDA_STEP (60 samples) not EDA_SAMPLES (120 samples)
    n_windows = (min_len - EDA_SAMPLES) // EDA_STEP + 1 if min_len >= EDA_SAMPLES else 0

    for w in range(n_windows):
        start = w * EDA_STEP
        end   = start + EDA_SAMPLES

        # Determine label for this window
        label = align_label_to_window(labels, start, EDA_SAMPLES)
        if label == -1:
            continue   # undefined or meditation window — skip

        bvp_win = bvp_4hz[start:end]
        eda_win = eda_raw[start:end]

        hrv = hrv_features(bvp_win, fs=float(EDA_FS))
        eda = eda_features(eda_win, fs=float(EDA_FS))

        row = {
            "subject"          : subject_id,
            "window_start_sec" : float(start / EDA_FS),
            **hrv,
            **eda,
            "label"            : label,
        }
        rows.append(row)

    # Release memory immediately
    del data, bvp_raw, eda_raw, bvp_4hz, labels
    gc.collect()

    log.info(
        "  %s: %d windows extracted (%s)",
        subject_id,
        len(rows),
        ", ".join(f"{LABEL_NAMES[v]}={sum(1 for r in rows if r['label']==v)}" for v in [0,1,2])
    )

    # Delete pkl to free disk space
    if delete_after:
        try:
            pkl_path.unlink()
            log.info("  Deleted %s to free disk space.", pkl_path.name)
        except Exception as e:
            log.warning("  Could not delete %s: %s", pkl_path.name, e)

    return rows


# ── Main ──────────────────────────────────────────────────────────────────────


def main() -> None:
    """Process all WESAD pkl files found under data/raw/wesad_raw/, write WESAD.csv."""
    log = setup_logging()

    # Resolve project root regardless of where this script is placed.
    # Works whether the script is in the project root OR in data/processed/.
    script_path = Path(__file__).resolve()
    script_dir = script_path.parent
    
    # Walk up to find the directory that contains both ml/ and data/ folders
    root = None
    for candidate in [script_dir, script_dir.parent, script_dir.parent.parent, script_dir.parent.parent.parent]:
        if (candidate / "ml").is_dir() and (candidate / "data").is_dir():
            root = candidate
            break
    
    if root is None:
        raise RuntimeError(f"Could not find project root from script location {script_path}")

    log.info("Project root resolved to: %s", root)

    raw_dir = root / "data" / "raw" / "wesad_raw"
    out_csv = root / "data" / "raw" / "WESAD.csv"

    if not raw_dir.exists():
        log.error(
            "Input directory not found: %s\n"
            "Create it and place WESAD pkl files (SXX.pkl) inside.",
            raw_dir,
        )
        raise FileNotFoundError(str(raw_dir))

    # Support both flat layout (wesad_raw/S4.pkl) and
    # subfolder layout (wesad_raw/S4/S4.pkl) — WESAD zip uses subfolders
    pkl_files = sorted(raw_dir.glob("S*.pkl"))           # flat
    if not pkl_files:
        pkl_files = sorted(raw_dir.glob("*/S*.pkl"))     # one level deep (WESAD default)
    if not pkl_files:
        pkl_files = sorted(raw_dir.glob("**/S*.pkl"))    # any depth fallback
    if not pkl_files:
        log.error(
            "No SXX.pkl files found in %s\n"
            "Expected layout:  wesad_raw/S4/S4.pkl  (WESAD default after unzip)\n"
            "   or flat:       wesad_raw/S4.pkl",
            raw_dir,
        )
        raise FileNotFoundError(f"No pkl files found under {raw_dir}")

    log.info("Found %d pkl files: %s", len(pkl_files), [p.name for p in pkl_files])

    # Skip subjects already in WESAD.csv so re-running is always safe
    if out_csv.exists():
        already_done = set(pd.read_csv(out_csv)["subject"].unique())
        skipped = [p for p in pkl_files if p.stem in already_done]
        pkl_files = [p for p in pkl_files if p.stem not in already_done]
        if skipped:
            log.info("Already processed — skipping: %s", [p.name for p in skipped])
        if not pkl_files:
            log.info("All subjects in this batch are already in WESAD.csv. Nothing to do.")
            log.info("Subjects done so far: %s", sorted(already_done))
            return

    log.info("Processing one subject at a time to minimise disk usage.")
    log.info("Each pkl will be DELETED after feature extraction.")
    log.info("=" * 60)

    all_rows: list[dict] = []

    for pkl_path in pkl_files:
        rows = process_subject(pkl_path, log, delete_after=True)
        all_rows.extend(rows)
        log.info("Running total: %d windows", len(all_rows))
        log.info("-" * 40)

    if not all_rows:
        log.error("No valid windows extracted. Check pkl file structure.")
        return

    df_new = pd.DataFrame(all_rows)

    # Drop windows with any NaN feature (typically < 2% from edge windows)
    before = len(df_new)
    df_new = df_new.dropna(subset=FEATURE_COLS)
    dropped = before - len(df_new)
    if dropped > 0:
        log.warning("Dropped %d windows with NaN features (edge/artefact windows).", dropped)

    # Column order matching original WESAD.csv schema
    col_order = ["subject", "window_start_sec"] + FEATURE_COLS + ["label"]
    df_new = df_new[col_order]

    out_csv.parent.mkdir(parents=True, exist_ok=True)

    # APPEND to existing CSV so you can add one subject at a time
    if out_csv.exists():
        df_existing = pd.read_csv(out_csv)
        already_done = set(df_existing["subject"].unique())
        new_subjects = set(df_new["subject"].unique())
        overlap = already_done & new_subjects
        if overlap:
            log.warning(
                "Subject(s) %s already in WESAD.csv — skipping duplicates.", overlap
            )
            df_new = df_new[~df_new["subject"].isin(overlap)]
        if df_new.empty:
            log.info("Nothing new to add. WESAD.csv unchanged.")
            log.info("Subjects already processed: %s", sorted(already_done))
            return
        df_combined = pd.concat([df_existing, df_new], ignore_index=True)
        log.info("Appended %d new rows to existing WESAD.csv.", len(df_new))
    else:
        df_combined = df_new
        log.info("Created new WESAD.csv with %d rows.", len(df_combined))

    df_combined.to_csv(out_csv, index=False)

    log.info("=" * 60)
    log.info("WESAD.csv updated → %s", out_csv)
    log.info("Total windows: %d | Subjects processed so far: %d (%s)",
             len(df_combined),
             df_combined["subject"].nunique(),
             sorted(df_combined["subject"].unique()))
    log.info("Label distribution: %s", dict(df_combined["label"].value_counts().sort_index()))
    log.info("Progress: %d / 15 subjects done.", df_combined["subject"].nunique())
    log.info("Drop the next SXX.pkl into data/raw/wesad_raw/ and run again.")


if __name__ == "__main__":
    main()