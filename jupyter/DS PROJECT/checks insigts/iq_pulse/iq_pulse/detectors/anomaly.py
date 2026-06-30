"""Anomaly detector: latest point vs learned seasonal baseline (robust z-score)."""
from __future__ import annotations

from .base import Detector, DetectorContext
from .util import estimate_impact, pct_change, severity_from_z, confidence_from_history
from ..insights.model import Insight
from ..learning.baselines import SeasonalBaseline
from ..metrics.catalog import METRIC_CATALOG

# metrics we scan for point anomalies
WATCH = [
    "total_brokerage", "fno_brokerage", "eq_brokerage", "mtf_brokerage",
    "intraday_brokerage", "delivery_brokerage", "etf_brokerage",
    "orders", "turnover", "mtu", "cross_sell_rate", "brokerage_per_order",
    "investment_idea_share",
]


class AnomalyDetector(Detector):
    name = "anomaly"
    enabled_key = "detectors.anomaly.enabled"

    def detect(self, ctx: DetectorContext) -> list[Insight]:
        warn_z = float(ctx.cfg("detectors.anomaly.warn_z", 2.5))
        crit_z = float(ctx.cfg("detectors.anomaly.z_threshold", 3.0))
        bl = SeasonalBaseline(
            trailing_days=int(ctx.cfg("baselines.trailing_days", 56)),
            seasonality=ctx.cfg("baselines.seasonality", "weekday"),
            min_history=int(ctx.cfg("baselines.min_history_days", 21)),
        )
        out: list[Insight] = []
        for metric in WATCH:
            s = ctx.panel.series(metric)
            if metric not in ctx.panel.totals.columns or s.empty:
                continue
            s = s[s.index <= ctx.asof]
            est = bl.fit_predict_last(s)
            if est is None or abs(est.z) < warn_z:
                continue
            md = METRIC_CATALOG.get(metric)
            value = float(s.iloc[-1])
            direction = "up" if est.z > 0 else "down"
            sev = severity_from_z(est.z, warn_z, crit_z)
            pct = pct_change(value, est.expected)
            # suppress degenerate flags: a metric that barely moved in % terms
            # (e.g. a near-constant ratio wobbling within rounding) is not news.
            if abs(pct) < float(ctx.cfg("detectors.anomaly.min_pct", 0.05)):
                continue
            impact = estimate_impact(metric, value, est.expected, ctx)
            good = md.higher_is_better if md else True
            verdict = "favourable" if (direction == "up") == good else "adverse"
            label = md.label if md else metric
            out.append(Insight(
                area=md.area if md else "Revenue",
                detector=self.name,
                metric=metric,
                title=f"{label} {direction} {abs(pct)*100:.0f}% vs normal ({verdict})",
                narrative=(f"{label} = {value:,.0f} on {ctx.asof.date()}, "
                           f"{abs(est.z):.1f}σ {direction} from the learned seasonal "
                           f"baseline of {est.expected:,.0f} "
                           f"(±MAD {est.mad:,.0f}, {est.n}d history)."),
                direction=direction,
                magnitude=round(abs(est.z), 3),
                value=value,
                baseline=round(est.expected, 2),
                severity=sev,
                impact_inr=impact,
                confidence=confidence_from_history(est.n),
                recommended_action=(
                    "Investigate immediately; check upstream pipeline + product flags."
                    if verdict == "adverse" and sev == sev.CRITICAL
                    else "Confirm whether driven by a real behaviour shift or data issue."),
                segment={},
                evidence={"z": round(est.z, 3), "expected": round(est.expected, 2),
                          "mad": round(est.mad, 2), "pct_change": round(pct, 4)},
                cadence=ctx.cadence,
                asof=str(ctx.asof.date()),
            ))
        return out
