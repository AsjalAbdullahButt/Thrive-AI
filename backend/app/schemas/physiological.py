from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class EstimateRequest(BaseModel):
    session_id: str
    hr_value: float = Field(description="Raw heart rate in bpm, stored on the row")
    gsr_value: float = Field(description="Raw GSR/EDA in microsiemens, stored on row")
    hrv_rmssd: float | None = None
    hrv_sdnn: float | None = None
    # The feature vector matching the model's resolved contract. Validated
    # server-side against the artifact's feature order (never hardcoded here).
    features: dict[str, float]


class EstimateResponse(BaseModel):
    reading_id: str
    estimated_stress: float
    stress_category: str
    probabilities: dict[str, float]
    # Argmax class -> semantic state ({calm|stressed|amused}) + its probability.
    stress_state: str
    confidence: float
    # True when the estimate used the caller's per-user calibration baseline
    # (PER_USER_CALIBRATION on + enough prior readings); False = cold-start.
    calibrated: bool = False


class ReadingOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    reading_id: str
    session_id: str
    timestamp: datetime
    hr_value: float
    gsr_value: float
    hrv_rmssd: float | None = None
    hrv_sdnn: float | None = None
    estimated_stress: float | None = None
    stress_category: str | None = None
