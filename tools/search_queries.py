#!/usr/bin/env python3
"""Search local Redash exports — works like Redash search (name, tags, SQL text)."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from paths import REDASH

INDEX = REDASH / "catalog" / "index.json"


def load_catalog() -> dict:
    if not INDEX.is_file():
        print("No catalog found. Run: python sync_queries.py", file=sys.stderr)
        sys.exit(1)
    return json.loads(INDEX.read_text(encoding="utf-8"))


def score(query: str, entry: dict) -> int:
    q = query.lower().strip()
    if not q:
        return 0
    text = entry.get("search_text") or ""
    name = (entry.get("name") or "").lower()
    s = 0
    if q in name:
        s += 100
    if name.startswith(q):
        s += 50
    for tag in entry.get("tags") or []:
        if q in tag.lower():
            s += 40
    for cat in entry.get("categories") or []:
        if q in cat.lower():
            s += 30
    if q in text:
        s += 20 + text.count(q)
    return s


def main() -> int:
    parser = argparse.ArgumentParser(description="Search exported Redash queries")
    parser.add_argument("query", nargs="?", default="", help="Search term (like Redash search box)")
    parser.add_argument("--date", help="Filter by updated date YYYY-MM-DD")
    parser.add_argument("--from-date", help="Updated on or after YYYY-MM-DD")
    parser.add_argument("--to-date", help="Updated on or before YYYY-MM-DD")
    parser.add_argument("--category", help="Filter by category (onboarding, funnel, lk1_ob_data_prep, ...)")
    parser.add_argument("--product", help="Filter by product bucket (eq, mf, mtf, fno, onboarding, general)")
    parser.add_argument("--scheduled", action="store_true", help="Only scheduled / AWS folder queries")
    parser.add_argument("--major", action="store_true", help="P1+P2 tiers only (legacy flag)")
    parser.add_argument("--tier", choices=["P1", "P2", "P3", "P4"], help="Filter by importance tier")
    parser.add_argument("--sort", choices=["updated", "name", "id", "recent"], default="updated")
    parser.add_argument("--limit", type=int, default=25)
    parser.add_argument("--open-file", action="store_true", help="Print full file path for top hit")
    args = parser.parse_args()

    catalog = load_catalog()
    entries = list(catalog.get("queries") or [])

    if args.date:
        ids = set(catalog.get("by_date", {}).get(args.date, []))
        entries = [e for e in entries if e["id"] in ids]
    if args.from_date:
        entries = [e for e in entries if (e.get("updated_at") or "")[:10] >= args.from_date]
    if args.to_date:
        entries = [e for e in entries if (e.get("updated_at") or "")[:10] <= args.to_date]
    if args.category:
        ids = set(catalog.get("by_category", {}).get(args.category, []))
        entries = [e for e in entries if e["id"] in ids]
    if args.product:
        entries = [e for e in entries if args.product in (e.get("products") or [])]
    if args.scheduled:
        entries = [e for e in entries if e.get("schedule")]
    if args.major:
        entries = [e for e in entries if e.get("importance_tier") in ("P1", "P2")]
    if args.tier:
        entries = [e for e in entries if e.get("importance_tier") == args.tier]

    if args.query:
        scored = [(score(args.query, e), e) for e in entries]
        scored = [(s, e) for s, e in scored if s > 0]
        scored.sort(key=lambda x: (-x[0], x[1].get("updated_at") or ""), reverse=False)
        results = [e for _, e in scored[: args.limit]]
    else:
        results = entries
        if args.sort == "name":
            results.sort(key=lambda e: (e.get("name") or "").lower())
        elif args.sort == "id":
            results.sort(key=lambda e: e["id"], reverse=True)
        elif args.sort == "recent":
            results.sort(
                key=lambda e: (e.get("recent_access_rank") is None, e.get("recent_access_rank") or 9999)
            )
        else:
            results.sort(key=lambda e: e.get("updated_at") or "", reverse=True)
        results = results[: args.limit]

    if not results:
        print("No matches.")
        return 0

    print(f"{'ID':>6}  {'UPDATED':10}  {'FILE'}")
    print("-" * 80)
    for e in results:
        print(f"{e['id']:>6}  {(e.get('updated_at') or '')[:10]}  {e['file']}")
        print(f"        {e['name']}")
        meta = []
        if e.get("categories"):
            meta.append("cat:" + ",".join(e["categories"]))
        if e.get("tags"):
            meta.append("tags:" + ",".join(e["tags"]))
        if e.get("importance_tier"):
            meta.append(f"tier:{e['importance_tier']} ({e.get('importance_pct')}%)")
        elif e.get("is_major"):
            meta.append("MAJOR")
        if meta:
            print(f"        {' | '.join(meta)}")
        print()

    if args.open_file and results:
        print(REDASH / results[0]["file"])

    return 0


if __name__ == "__main__":
    sys.exit(main())
