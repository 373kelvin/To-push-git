"""Shared helpers for detectors: ₹ impact sizing and severity mapping."""
from __future__ import annotations

from ..insights.model import Severity
from ..metrics.catalog import METRIC_CATALOG


def severity_from_z(z: float, warn_z: float, crit_z: float) -> Severity:
    az = abs(z)
    if az >= crit_z:
        return Severity.CRITICAL
    if az >= warn_z:
        return Severity.WARN
    return Severity.INFO


def estimate_impact(metric: str, value: float, baseline: float, ctx) -> float:
    """Translate a deviation into a rough ₹ figure for prioritization."""
    md = METRIC_CATALOG.get(metric)
    delta = abs((value or 0) - (baseline or 0))
    if md is None:
        return delta
    if md.impact_kind == "revenue":
        return delta                                   # already ₹ (brokerage/turnover)
    if md.impact_kind == "count" and md.unit == "orders":
        return delta * float(ctx.cfg("economics.avg_brokerage_per_order", 18.0))
    if md.impact_kind == "count" and md.unit == "users":
        return delta * float(ctx.cfg("economics.churn_ltv_inr", 1500.0)) * 0.05
    # rates / ratios: scale by recent total brokerage as a proxy for materiality
    total = ctx.panel.series("total_brokerage")
    proxy = float(total.tail(7).mean()) if len(total) else 0.0
    return (delta / 100.0) * proxy if md.impact_kind == "rate" else delta * proxy * 0.01


def pct_change(value: float, baseline: float) -> float:
    if not baseline:
        return 0.0
    return (value - baseline) / abs(baseline)


def confidence_from_history(n: int, target: int = 56) -> float:
    return round(min(1.0, max(0.3, n / float(target))), 3)
