"""Segment-shift detector: when a total moves, attribute it to the driving segments.

This is the 'why' layer - it answers "what drove the change?" via contribution
decomposition against each segment's own recent baseline.
"""
from __future__ import annotations

import numpy as np
import pandas as pd

from .base import Detector, DetectorContext
from .util import confidence_from_history
from ..insights.model import Insight, Severity

# (metric, dim) pairs to decompose
TARGETS = [("brokerage", "sub_product"), ("brokerage", "platform"), ("orders", "sub_product")]
AREA_BY_METRIC = {"brokerage": "Revenue", "orders": "Trading Behavior"}
LABEL = {"brokerage": "Brokerage", "orders": "Orders"}


class SegmentShiftDetector(Detector):
    name = "segment_shift"
    enabled_key = "detectors.segment_shift.enabled"

    def detect(self, ctx: DetectorContext) -> list[Insight]:
        top_k = int(ctx.cfg("detectors.segment_shift.top_k", 3))
        base_days = min(int(ctx.cfg("baselines.trailing_days", 56)), 28)
        out: list[Insight] = []

        for metric, dim in TARGETS:
            piv = self._pivot(ctx, metric, dim)
            if piv is None or ctx.asof not in piv.index:
                continue
            prior = piv[piv.index < ctx.asof].tail(base_days)
            # weekday-aware baseline: compare like-with-like (Mon vs Mons, etc.)
            same_wd = prior[prior.index.dayofweek == ctx.asof.dayofweek]
            hist = same_wd if len(same_wd) >= 3 else prior
            if len(hist) < 3 or len(prior) < 14:
                continue
            now = piv.loc[ctx.asof]
            base = hist.mean()
            total_now, total_base = float(now.sum()), float(base.sum())
            if total_base <= 0:
                continue
            pct = (total_now - total_base) / total_base
            if abs(pct) < 0.10:
                continue

            seg_delta = (now - base).sort_values()
            total_delta = float(seg_delta.sum())
            if abs(total_delta) < 1e-6:
                continue
            direction = "down" if total_delta < 0 else "up"
            # pick the segments contributing most in the same direction as the total
            same_dir = seg_delta[seg_delta * np.sign(total_delta) > 0]
            drivers = same_dir.reindex(
                same_dir.abs().sort_values(ascending=False).index).head(top_k)

            parts = []
            for seg, d in drivers.items():
                share = d / total_delta * 100
                parts.append(f"{seg} ({share:.0f}% of the move, {d:+,.0f})")
            driver_txt = "; ".join(parts)

            sev = Severity.INFO
            if direction == "down":
                sev = Severity.CRITICAL if pct < -0.25 else Severity.WARN

            out.append(Insight(
                area=AREA_BY_METRIC.get(metric, "Revenue"),
                detector=self.name,
                metric=metric,
                title=(f"{LABEL.get(metric, metric)} {direction} {abs(pct)*100:.0f}% by "
                       f"{dim} - led by {drivers.index[0]}"),
                narrative=(f"Total {metric} = {total_now:,.0f} vs weekday-adjusted "
                           f"baseline {total_base:,.0f} ({pct*100:+.0f}%). "
                           f"Attribution by {dim}: {driver_txt}."),
                direction=direction,
                magnitude=round(abs(pct), 3),
                value=round(total_now, 2),
                baseline=round(total_base, 2),
                severity=sev,
                impact_inr=abs(total_delta) if metric in ("brokerage", "turnover")
                else abs(total_delta) * float(ctx.cfg("economics.avg_brokerage_per_order", 18.0)),
                confidence=confidence_from_history(len(hist)),
                recommended_action=(f"Drill into {dim}={drivers.index[0]} first - it owns the "
                                    f"largest share of the change."),
                segment={dim: str(drivers.index[0])},
                evidence={"pct_change": round(pct, 4),
                          "drivers": {str(k): round(float(v), 2) for k, v in drivers.items()},
                          "dim": dim},
                cadence=ctx.cadence,
                asof=str(ctx.asof.date()),
            ))
        return out

    @staticmethod
    def _pivot(ctx: DetectorContext, metric: str, dim: str) -> pd.DataFrame | None:
        long = ctx.panel.long
        m = long[(long["metric"] == metric) & (long["dim"] == dim)]
        if m.empty:
            return None
        piv = m.pivot_table(index="date", columns="segment", values="value",
                            aggfunc="sum").fillna(0.0).sort_index()
        return piv
