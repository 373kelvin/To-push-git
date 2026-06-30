"""Trend detector: sustained directional drift over several weeks (robust slope)."""
from __future__ import annotations

import numpy as np
from scipy import stats

from .base import Detector, DetectorContext
from .util import estimate_impact, confidence_from_history
from ..insights.model import Insight, Severity
from ..metrics.catalog import METRIC_CATALOG

WATCH = ["total_brokerage", "fno_brokerage", "mtf_brokerage", "mtu",
         "cross_sell_rate", "turnover", "active_users_7d"]


class TrendDetector(Detector):
    name = "trend"
    enabled_key = "detectors.trend.enabled"

    def detect(self, ctx: DetectorContext) -> list[Insight]:
        min_weeks = int(ctx.cfg("detectors.trend.min_weeks", 3))
        min_weekly = float(ctx.cfg("detectors.trend.min_weekly_pct", 0.04))
        out: list[Insight] = []

        for metric in WATCH:
            s = ctx.panel.series(metric)
            if s.empty:
                continue
            s = s[s.index <= ctx.asof]
            weekly = s.resample("W").mean().dropna()
            if len(weekly) < min_weeks + 1:
                continue
            recent = weekly.tail(min_weeks + 1)
            x = np.arange(len(recent))
            y = recent.values.astype(float)
            if np.allclose(y, y[0]):
                continue
            slope, intercept, r, p, se = stats.linregress(x, y)
            level = float(np.mean(y))
            if level == 0:
                continue
            weekly_pct = slope / abs(level)
            if abs(weekly_pct) < min_weekly or p > 0.1 or abs(r) < 0.7:
                continue

            md = METRIC_CATALOG.get(metric)
            direction = "up" if slope > 0 else "down"
            good = md.higher_is_better if md else True
            verdict = "favourable" if (direction == "up") == good else "adverse"
            sev = Severity.WARN if verdict == "adverse" else Severity.INFO
            projected = float(y[-1] + slope)   # next-week projection
            impact = estimate_impact(metric, y[-1], y[0], ctx)
            label = md.label if md else metric
            out.append(Insight(
                area=md.area if md else "Revenue",
                detector=self.name,
                metric=metric,
                title=f"{label} trending {direction} ~{abs(weekly_pct)*100:.0f}%/week ({verdict})",
                narrative=(f"{label} has moved {direction} for {min_weeks} consecutive weeks "
                           f"(slope {slope:,.1f}/wk, R²={r*r:.2f}, p={p:.3f}). "
                           f"If it holds, next week ≈ {projected:,.0f}."),
                direction=direction,
                magnitude=round(abs(weekly_pct), 3),
                value=round(float(y[-1]), 2),
                baseline=round(float(y[0]), 2),
                severity=sev,
                impact_inr=impact,
                confidence=confidence_from_history(len(weekly) * 7),
                recommended_action=("Lean in / double down" if verdict == "favourable"
                                    else "Diagnose the slow bleed before it compounds."),
                segment={},
                evidence={"slope_per_week": round(float(slope), 3), "r2": round(float(r*r), 3),
                          "p_value": round(float(p), 4), "weeks": min_weeks},
                cadence=ctx.cadence,
                asof=str(ctx.asof.date()),
            ))
        return out
