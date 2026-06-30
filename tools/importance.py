#!/usr/bin/env python3
"""Importance scoring via bell-curve tiers (replaces binary major flag)."""

from __future__ import annotations

import json
import math
import re
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path

GENERIC_NAMES = frozenset(
    {"new query", "query", "untitled", "copy", "test", "temp", "draft", "backup"}
)

# Percentile cutoffs → tier (bell-curve style: few at top, most in middle/low)
TIER_CUTOFFS = [
    (90, "P1"),  # top ~10% — critical
    (75, "P2"),  # next ~15% — high
    (40, "P3"),  # middle ~35% — medium
    (0, "P4"),   # bottom ~40% — low
]

TIER_LABELS = {
    "P1": "critical",
    "P2": "high",
    "P3": "medium",
    "P4": "low",
}


def normalize_name(name: str) -> str:
    n = (name or "").lower().strip()
    n = re.sub(r"\([^)]*\)", " ", n)
    n = re.sub(r"\b(prt|v\d+|copy|backup|draft|test)\b", " ", n)
    n = re.sub(r"\d{4}[-/]\d{2}[-/]\d{2}", " ", n)
    n = re.sub(r"[^\w\s]", " ", n)
    n = re.sub(r"\s+", " ", n).strip()
    return n or "unnamed"


def hits_score(recent_rank: int | None) -> tuple[float, str | None]:
    if recent_rank is None:
        return 0.0, None
    if recent_rank <= 3:
        return 40.0, f"top_recent_hit_rank_{recent_rank}"
    if recent_rank <= 10:
        return 32.0, f"recent_hit_rank_{recent_rank}"
    if recent_rank <= 25:
        return 22.0, f"recent_hit_rank_{recent_rank}"
    if recent_rank <= 80:
        return 12.0, f"recent_hit_rank_{recent_rank}"
    return 0.0, None


def recency_score(updated_at: str | None) -> tuple[float, str | None]:
    if not updated_at:
        return 0.0, None
    try:
        dt = datetime.fromisoformat(updated_at.replace("Z", "+00:00"))
        days = (datetime.now(timezone.utc) - dt).days
    except ValueError:
        return 0.0, None
    if days <= 7:
        return 18.0, "updated_last_7d"
    if days <= 21:
        return 12.0, "updated_last_21d"
    if days <= 45:
        return 6.0, "updated_last_45d"
    if days <= 90:
        return 2.0, "updated_last_90d"
    return 0.0, None


def complexity_score(sql_lines: int) -> tuple[float, str | None]:
    if sql_lines >= 120:
        return 12.0, "sql_very_long"
    if sql_lines >= 80:
        return 8.0, "sql_long"
    if sql_lines >= 40:
        return 4.0, "sql_medium"
    return 0.0, None


def duplicate_name_score(norm_name: str, cluster_size: int) -> tuple[float, str | None]:
    if cluster_size <= 1:
        return 0.0, None
    if norm_name in GENERIC_NAMES:
        # many "New Query" — clutter, small penalty not boost
        return -5.0, f"generic_name_dup_x{cluster_size}"
    if cluster_size >= 5:
        return 14.0, f"named_cluster_x{cluster_size}"
    if cluster_size >= 3:
        return 9.0, f"named_cluster_x{cluster_size}"
    return 5.0, f"named_cluster_x{cluster_size}"


def percentile_rank(value: float, all_values: list[float]) -> float:
    if not all_values:
        return 0.0
    below = sum(1 for v in all_values if v < value)
    equal = sum(1 for v in all_values if v == value)
    return 100.0 * (below + 0.5 * equal) / len(all_values)


def tier_from_percentile(pct: float) -> str:
    for cutoff, tier in TIER_CUTOFFS:
        if pct >= cutoff:
            return tier
    return "P4"


def build_name_clusters(entries: list[dict]) -> dict[int, dict]:
    buckets: dict[str, list[dict]] = defaultdict(list)
    for e in entries:
        norm = normalize_name(e.get("name") or "")
        e["_norm_name"] = norm
        buckets[norm].append(e)

    out: dict[int, dict] = {}
    for norm, group in buckets.items():
        size = len(group)
        for e in group:
            out[e["id"]] = {
                "norm_name": norm,
                "name_cluster_size": size,
                "name_cluster_ids": [x["id"] for x in group],
            }
    return out


def score_entries(entries: list[dict]) -> tuple[list[dict], dict]:
    clusters = build_name_clusters(entries)
    raw_scores: list[float] = []

    for e in entries:
        signals: list[str] = []
        score = 0.0

        hs, sig = hits_score(e.get("recent_access_rank"))
        score += hs
        if sig:
            signals.append(sig)

        rs, sig = recency_score(e.get("updated_at"))
        score += rs
        if sig:
            signals.append(sig)

        cs, sig = complexity_score(e.get("sql_lines") or 0)
        score += cs
        if sig:
            signals.append(sig)

        cl = clusters[e["id"]]
        ds, sig = duplicate_name_score(cl["norm_name"], cl["name_cluster_size"])
        score += ds
        if sig:
            signals.append(sig)

        if e.get("is_favorite"):
            score += 15.0
            signals.append("favorited")
        if e.get("schedule"):
            score += 20.0
            signals.append("scheduled")

        e["importance_raw"] = round(score, 2)
        e["importance_signals"] = signals
        e["name_cluster_size"] = cl["name_cluster_size"]
        e["name_cluster_ids"] = cl["name_cluster_ids"]
        raw_scores.append(score)

    for e in entries:
        pct = percentile_rank(e["importance_raw"], raw_scores)
        tier = tier_from_percentile(pct)
        e["importance_pct"] = round(pct, 1)
        e["importance_tier"] = tier
        e["importance_label"] = TIER_LABELS[tier]
        # legacy compat for filters that expected bool
        e["is_major"] = tier in ("P1", "P2")

    dist = build_distribution(raw_scores)
    meta = {
        "tiers": TIER_LABELS,
        "cutoffs_percentile": {t: c for c, t in TIER_CUTOFFS},
        "tier_counts": {t: sum(1 for e in entries if e["importance_tier"] == t) for t in TIER_LABELS},
        "distribution": dist,
        "scoring_notes": [
            "No runtime used.",
            "Hits = Redash recent-query rank.",
            "Duplicate clusters = same normalized name (generic names penalized).",
            "Final tier = percentile on raw score (bell-curve buckets).",
        ],
    }
    return entries, meta


def build_distribution(scores: list[float]) -> dict:
    if not scores:
        return {"bins": [], "mean": 0, "std": 0}
    mean = sum(scores) / len(scores)
    var = sum((s - mean) ** 2 for s in scores) / len(scores)
    std = math.sqrt(var)
    mn, mx = min(scores), max(scores)
    bins = []
    steps = 10
    if mx == mn:
        return {"bins": [{"lo": mn, "hi": mx, "count": len(scores)}], "mean": mean, "std": std}
    width = (mx - mn) / steps
    for i in range(steps):
        lo = mn + i * width
        hi = mn + (i + 1) * width
        count = sum(1 for s in scores if (lo <= s < hi) or (i == steps - 1 and s == hi))
        bins.append({"lo": round(lo, 1), "hi": round(hi, 1), "count": count})
    return {"bins": bins, "mean": round(mean, 2), "std": round(std, 2), "min": mn, "max": mx}


def save_importance_artifacts(entries: list[dict], meta: dict, catalog_dir: Path) -> None:
    catalog_dir.mkdir(parents=True, exist_ok=True)
    (catalog_dir / "importance_distribution.json").write_text(
        json.dumps(meta, indent=2), encoding="utf-8"
    )
    by_tier: dict[str, list[int]] = defaultdict(list)
    for e in entries:
        by_tier[e["importance_tier"]].append(e["id"])
    (catalog_dir / "by_tier.json").write_text(
        json.dumps({k: by_tier[k] for k in sorted(by_tier)}, indent=2), encoding="utf-8"
    )
