"""Driver-discovery detector: surfaces strong (possibly leading) relationships.

Scans pairs of metrics for strong correlations and simple lead-lag structure,
turning "these move together" into a hypothesis like "X leads Y by k days".
"""
from __future__ import annotations

import itertools

import numpy as np
import pandas as pd

from .base import Detector, DetectorContext
from ..insights.model import Insight, Severity
from ..metrics.catalog import METRIC_CATALOG

CANDIDATES = ["investment_idea_share", "fno_brokerage", "mtu", "orders",
              "cross_sell_rate", "turnover", "brokerage_per_order", "active_users_7d",
              "mtf_brokerage", "intraday_brokerage"]


class DriverDetector(Detector):
    name = "driver"
    enabled_key = "detectors.driver.enabled"

    def detect(self, ctx: DetectorContext) -> list[Insight]:
        thr = float(ctx.cfg("detectors.driver.min_abs_corr", 0.5))
        trailing = int(ctx.cfg("baselines.trailing_days", 56))
        cols = [m for m in CANDIDATES if m in ctx.panel.totals.columns]
        df = ctx.panel.totals[cols]
        df = df[df.index <= ctx.asof].tail(trailing).dropna(how="all")
        if len(df) < 21:
            return []
        df = df.fillna(df.median())

        findings = []
        for a, b in itertools.combinations(cols, 2):
            sa, sb = df[a], df[b]
            if sa.std() == 0 or sb.std() == 0:
                continue
            base = float(sa.corr(sb))
            best_corr, best_lag = base, 0
            for k in (1, 2, 3):
                c = float(sa.shift(k).corr(sb))   # a leads b by k
                if np.isfinite(c) and abs(c) > abs(best_corr):
                    best_corr, best_lag = c, k
                c2 = float(sb.shift(k).corr(sa))  # b leads a by k
                if np.isfinite(c2) and abs(c2) > abs(best_corr):
                    best_corr, best_lag = c2, -k
            # skip near-tautological couplings (e.g. orders vs turnover) - not insight
            if thr <= abs(best_corr) <= 0.97:
                findings.append((a, b, best_corr, best_lag))

        findings.sort(key=lambda t: abs(t[2]), reverse=True)
        out: list[Insight] = []
        for a, b, corr, lag in findings[:3]:
            la = METRIC_CATALOG.get(a).label if a in METRIC_CATALOG else a
            lb = METRIC_CATALOG.get(b).label if b in METRIC_CATALOG else b
            sign = "positively" if corr > 0 else "inversely"
            if lag > 0:
                rel = f"{la} appears to lead {lb} by {lag} day(s)"
            elif lag < 0:
                rel = f"{lb} appears to lead {la} by {abs(lag)} day(s)"
            else:
                rel = f"{la} and {lb} move together"
            out.append(Insight(
                area="Trading Behavior",
                detector=self.name,
                metric=f"{a}~{b}",
                title=f"{la} {sign} linked to {lb} (r={corr:.2f})",
                narrative=(f"Over the last {len(df)} days, {rel} ({sign}, r={corr:.2f}). "
                           f"Worth validating as a leading indicator / lever."),
                direction="up" if corr > 0 else "down",
                magnitude=round(abs(corr), 3),
                value=round(corr, 3),
                baseline=0.0,
                severity=Severity.INFO,
                impact_inr=0.0,
                confidence=round(min(0.9, abs(corr)), 2),
                recommended_action="Validate causality before acting; candidate leading signal.",
                segment={},
                evidence={"corr": round(corr, 3), "lag_days": lag, "window": len(df)},
                cadence=ctx.cadence,
                asof=str(ctx.asof.date()),
            ))
        return out
