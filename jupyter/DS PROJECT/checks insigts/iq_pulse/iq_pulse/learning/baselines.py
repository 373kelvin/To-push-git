"""Adaptive seasonal baselines.

Learns the 'normal' level of a daily metric from a trailing window, capturing
weekday seasonality, and exposes a robust z-score for the latest point. Because
it re-estimates every run from recent data, thresholds move with the business -
nothing is hardcoded.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np
import pandas as pd


def robust_z(value: float, center: float, mad: float) -> float:
    """Median-absolute-deviation z-score (0.6745 scaling -> ~ std-normal)."""
    if mad is None or mad <= 1e-9:
        return 0.0
    return 0.6745 * (value - center) / mad


@dataclass
class BaselineEstimate:
    expected: float           # seasonally-adjusted expected level
    center: float             # residual center (≈0)
    mad: float                # residual dispersion
    z: float                  # robust z of the latest residual
    n: int                    # history points used


class SeasonalBaseline:
    """Weekday-seasonal baseline over a trailing window.

    expected(d) = level(trailing median) * weekday_factor(d)
    residual    = actual - expected ; z = robust_z(residual)
    """

    def __init__(self, trailing_days: int = 56, seasonality: str = "weekday",
                 min_history: int = 21):
        self.trailing_days = trailing_days
        self.seasonality = seasonality
        self.min_history = min_history

    def fit_predict_last(self, series: pd.Series) -> BaselineEstimate | None:
        s = series.dropna().sort_index()
        if len(s) < self.min_history:
            return None
        hist = s.iloc[-(self.trailing_days + 1):]
        target_date = hist.index[-1]
        train = hist.iloc[:-1]
        actual = float(hist.iloc[-1])
        if len(train) < self.min_history:
            return None

        level = float(np.median(train.values))
        if self.seasonality == "weekday" and level != 0:
            wd = pd.Series(train.values, index=train.index).groupby(
                train.index.dayofweek).median()
            overall = float(np.median(train.values))
            factor = wd / overall if overall != 0 else wd * 0 + 1.0
            f = float(factor.get(target_date.dayofweek, 1.0))
            if not np.isfinite(f) or f <= 0:
                f = 1.0
        else:
            f = 1.0

        expected = level * f
        # residuals over training, using the same weekday model
        if self.seasonality == "weekday" and overall_safe(train):
            wd_full = pd.Series(train.values, index=train.index).groupby(
                train.index.dayofweek).transform("median")
            resid = train.values - wd_full.values
        else:
            resid = train.values - level
        center = float(np.median(resid))
        mad = float(np.median(np.abs(resid - center)))
        z = robust_z(actual - expected, center, mad)
        return BaselineEstimate(expected=expected, center=center, mad=mad,
                                z=float(z), n=len(train))


def overall_safe(train: pd.Series) -> bool:
    return float(np.median(train.values)) != 0
