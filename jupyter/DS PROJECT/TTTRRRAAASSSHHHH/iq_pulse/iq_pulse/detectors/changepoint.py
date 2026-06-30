"""Changepoint detector: finds a sustained level-shift (step) in a metric series."""
from __future__ import annotations

import numpy as np
from scipy import stats

from .base import Detector, DetectorContext
from .util import estimate_impact, confidence_from_history
from ..insights.model import Insight, Severity
from ..metrics.catalog import METRIC_CATALOG

WATCH = [
    "cross_sell_rate", "brokerage_per_order", "avg_products_per_user",
    "mkt_lmt_ratio", "buy_sell_ratio", "investment_idea_share", "total_brokerage",
]


class ChangepointDetector(Detector):
    name = "changepoint"
    enabled_key = "detectors.changepoint.enabled"

    def detect(self, ctx: DetectorContext) -> list[Insight]:
        min_seg = int(ctx.cfg("detectors.changepoint.min_segment", 7))
        min_shift = float(ctx.cfg("detectors.changepoint.min_shift_pct", 0.12))
        trailing = int(ctx.cfg("baselines.trailing_days", 56))
        out: list[Insight] = []

        for metric in WATCH:
            s = ctx.panel.series(metric)
            if s.empty:
                continue
            s = s[s.index <= ctx.asof].tail(trailing)
            vals = s.values.astype(float)
            n = len(vals)
            if n < 2 * min_seg + 1:
                continue

            best_t, best_stat = None, 0.0
            for t in range(min_seg, n - min_seg):
                a, b = vals[:t], vals[t:]
                pooled = np.std(vals) or 1e-9
                stat = abs(b.mean() - a.mean()) / pooled
                if stat > best_stat:
                    best_stat, best_t = stat, t
            if best_t is None:
                continue

            before, after = vals[:best_t], vals[best_t:]
            mu_b, mu_a = float(before.mean()), float(after.mean())
            if mu_b == 0:
                continue
            shift_pct = (mu_a - mu_b) / abs(mu_b)
            if abs(shift_pct) < min_shift:
                continue
            # significance of the shift
            try:
                _, pval = stats.ttest_ind(after, before, equal_var=False)
            except Exception:
                pval = 1.0
            if not np.isfinite(pval) or pval > 0.05:
                continue

            cp_date = s.index[best_t]
            md = METRIC_CATALOG.get(metric)
            direction = "up" if shift_pct > 0 else "down"
            good = md.higher_is_better if md else True
            verdict = "favourable" if (direction == "up") == good else "adverse"
            sev = Severity.WARN if verdict == "adverse" else Severity.INFO
            if verdict == "adverse" and abs(shift_pct) > 0.25:
                sev = Severity.CRITICAL
            impact = estimate_impact(metric, mu_a, mu_b, ctx) * len(after)
            label = md.label if md else metric
            out.append(Insight(
                area=md.area if md else "Revenue",
                detector=self.name,
                metric=metric,
                title=f"{label} stepped {direction} {abs(shift_pct)*100:.0f}% around {cp_date.date()}",
                narrative=(f"{label} shifted from ~{mu_b:,.2f} to ~{mu_a:,.2f} around "
                           f"{cp_date.date()} and has held there since "
                           f"(p={pval:.3f}). This is a structural change, not a one-day blip."),
                direction=direction,
                magnitude=round(abs(shift_pct), 3),
                value=round(mu_a, 3),
                baseline=round(mu_b, 3),
                severity=sev,
                impact_inr=impact,
                confidence=confidence_from_history(n),
                recommended_action=("Trace what changed on/around the changepoint date "
                                    "(release, pricing, campaign, market regime)."),
                segment={},
                evidence={"changepoint": str(cp_date.date()), "mean_before": round(mu_b, 3),
                          "mean_after": round(mu_a, 3), "p_value": round(float(pval), 4),
                          "shift_pct": round(shift_pct, 4)},
                cadence=ctx.cadence,
                asof=str(ctx.asof.date()),
            ))
        return out
