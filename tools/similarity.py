"""Approximate SQL similarity for matching Redash vs AWS scheduled queries."""

from __future__ import annotations

import re
from difflib import SequenceMatcher


def normalize_sql(sql: str) -> str:
    sql = re.sub(r"--[^\n]*", " ", sql)
    sql = re.sub(r"/\*.*?\*/", " ", sql, flags=re.S)
    sql = sql.lower()
    sql = re.sub(r"[^\w\s]", " ", sql)
    sql = re.sub(r"\s+", " ", sql).strip()
    return sql


def token_set(sql: str) -> set[str]:
    norm = normalize_sql(sql)
    stop = {
        "select", "from", "where", "and", "or", "as", "on", "join", "left", "right",
        "inner", "outer", "group", "by", "order", "having", "distinct", "case", "when",
        "then", "else", "end", "null", "not", "in", "is", "with", "union", "all",
        "insert", "into", "update", "delete", "create", "table", "varchar", "date",
    }
    return {t for t in norm.split() if len(t) > 2 and t not in stop}


def similarity_pct(a: str, b: str) -> float:
    if not a.strip() or not b.strip():
        return 0.0
    ta, tb = token_set(a), token_set(b)
    if not ta or not tb:
        return SequenceMatcher(None, normalize_sql(a), normalize_sql(b)).ratio() * 100
    jaccard = len(ta & tb) / len(ta | tb)
    seq = SequenceMatcher(None, normalize_sql(a)[:4000], normalize_sql(b)[:4000]).ratio()
    return round(100.0 * (0.55 * jaccard + 0.45 * seq), 1)


def find_matches(
    redash_items: list[dict],
    aws_items: list[dict],
    min_pct: float = 50.0,
    top_k: int = 5,
) -> list[dict]:
    """Return redash_id -> aws matches above threshold."""
    edges: list[dict] = []
    for rq in redash_items:
        rsql = rq.get("sql") or ""
        hits: list[tuple[float, dict]] = []
        for aw in aws_items:
            pct = similarity_pct(rsql, aw.get("sql") or "")
            if pct >= min_pct:
                hits.append((pct, aw))
        hits.sort(key=lambda x: -x[0])
        for pct, aw in hits[:top_k]:
            edges.append(
                {
                    "redash_id": rq["id"],
                    "redash_name": rq.get("name"),
                    "aws_id": aw["id"],
                    "aws_name": aw.get("name"),
                    "similarity_pct": pct,
                    "aws_status": aw.get("status"),
                }
            )
    return edges
