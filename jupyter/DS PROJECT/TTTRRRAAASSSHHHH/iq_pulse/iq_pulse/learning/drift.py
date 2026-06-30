"""Distribution-drift monitoring for the ML detectors.

Population Stability Index (PSI) compares a recent feature distribution against
the training distribution. PSI > 0.25 conventionally signals material drift and
triggers a 'retrain recommended' flag - this is how the ML models keep learning.
"""
from __future__ import annotations

import numpy as np
import pandas as pd


def population_stability_index(expected: np.ndarray, actual: np.ndarray,
                               bins: int = 10) -> float:
    expected = np.asarray(expected, dtype=float)
    actual = np.asarray(actual, dtype=float)
    expected = expected[np.isfinite(expected)]
    actual = actual[np.isfinite(actual)]
    if expected.size == 0 or actual.size == 0:
        return 0.0
    quantiles = np.unique(np.quantile(expected, np.linspace(0, 1, bins + 1)))
    if quantiles.size < 3:
        return 0.0
    quantiles[0], quantiles[-1] = -np.inf, np.inf
    e_pct = np.histogram(expected, bins=quantiles)[0] / max(expected.size, 1)
    a_pct = np.histogram(actual, bins=quantiles)[0] / max(actual.size, 1)
    e_pct = np.clip(e_pct, 1e-4, None)
    a_pct = np.clip(a_pct, 1e-4, None)
    return float(np.sum((a_pct - e_pct) * np.log(a_pct / e_pct)))


def drift_report(train_df: pd.DataFrame, recent_df: pd.DataFrame,
                 features: list[str], threshold: float = 0.25) -> dict:
    """Per-feature PSI + an overall retrain recommendation."""
    psi = {}
    for f in features:
        if f in train_df.columns and f in recent_df.columns:
            psi[f] = round(population_stability_index(
                train_df[f].values, recent_df[f].values), 4)
    drifted = {k: v for k, v in psi.items() if v > threshold}
    return {
        "psi": psi,
        "drifted_features": drifted,
        "max_psi": max(psi.values()) if psi else 0.0,
        "retrain_recommended": len(drifted) > 0,
    }
