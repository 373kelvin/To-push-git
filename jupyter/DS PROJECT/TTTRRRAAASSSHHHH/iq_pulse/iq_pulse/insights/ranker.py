"""Rank insights into a single ordered list using a weighted score."""
from __future__ import annotations

import math

from .model import Insight
from .store import InsightStore


def _norm_impact(impact_inr: float) -> float:
    """Squash ₹ impact into [0,1] with a log scale (₹0 -> 0, ~₹10L -> ~0.86)."""
    if impact_inr <= 0:
        return 0.0
    return min(1.0, math.log10(1 + impact_inr) / 7.0)


def rank_insights(insights: list[Insight], store: InsightStore,
                  weights: dict[str, float]) -> list[Insight]:
    w = {
        "severity": weights.get("severity", 0.30),
        "impact": weights.get("impact", 0.30),
        "novelty": weights.get("novelty", 0.20),
        "confidence": weights.get("confidence", 0.10),
        "trust": weights.get("trust", 0.10),
    }
    for ins in insights:
        ins.novelty = store.compute_novelty(ins)
        ins.trust = store.detector_trust(ins.detector)
        ins.score = round(
            w["severity"] * ins.severity.score
            + w["impact"] * _norm_impact(ins.impact_inr)
            + w["novelty"] * ins.novelty
            + w["confidence"] * float(ins.confidence)
            + w["trust"] * ins.trust,
            4,
        )
        ins.finalize_id()
    return sorted(insights, key=lambda x: x.score, reverse=True)
