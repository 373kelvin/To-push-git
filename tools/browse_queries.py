#!/usr/bin/env python3
"""Browse queries by date, category, or product."""

from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime
from pathlib import Path

from paths import AWS, REDASH

INDEX = REDASH / "catalog" / "index.json"
REDASH_ROOT = REDASH


def load_catalog() -> dict:
    if not INDEX.is_file():
        print("No catalog. Run: python3 sync_queries.py", file=sys.stderr)
        sys.exit(1)
    return json.loads(INDEX.read_text(encoding="utf-8"))


def entry_map(catalog: dict) -> dict[int, dict]:
    return {e["id"]: e for e in catalog.get("queries") or []}


def print_entries(entries: list[dict], show_folder: bool = True) -> None:
    if not entries:
        print("Nothing found.")
        return
    print(f"{'ID':>6}  {'UPDATED':10}  NAME")
    print("-" * 72)
    for e in entries:
        print(f"{e['id']:>6}  {(e.get('updated_at') or '')[:10]}  {e['name']}")
        if show_folder and e.get("file"):
            print(f"        → {e['file']}")
        if e.get("categories"):
            print(f"        cat: {', '.join(e['categories'])}")
        if e.get("products"):
            print(f"        product: {', '.join(e['products'])}")


def cmd_dates(catalog: dict) -> None:
    by_date = catalog.get("by_date") or {}
    print("Updated dates (newest first):\n")
    for day, ids in by_date.items():
        folder = REDASH / "by_date" / day
        print(f"  {day}  ({len(ids)} queries)  → by_date/{day}/")


def cmd_date(catalog: dict, day: str) -> None:
    ids = catalog.get("by_date", {}).get(day, [])
    if not ids:
        print(f"No queries updated on {day}")
        return
    em = entry_map(catalog)
    entries = [em[i] for i in ids if i in em]
    entries.sort(key=lambda e: e.get("updated_at") or "", reverse=True)
    print(f"Queries updated {day} ({len(entries)}):\n")
    print_entries(entries)


def cmd_date_range(catalog: dict, start: str, end: str) -> None:
    em = entry_map(catalog)
    entries = []
    for e in em.values():
        u = (e.get("updated_at") or "")[:10]
        if u and start <= u <= end:
            entries.append(e)
    entries.sort(key=lambda e: e.get("updated_at") or "", reverse=True)
    print(f"Queries updated {start} → {end} ({len(entries)}):\n")
    print_entries(entries)


def cmd_categories(catalog: dict) -> None:
    by_cat = catalog.get("by_category") or {}
    print("Categories:\n")
    for cat, ids in sorted(by_cat.items(), key=lambda x: (-len(x[1]), x[0])):
        print(f"  {cat}: {len(ids)}  → by_category/{cat}/")


def cmd_category(catalog: dict, name: str) -> None:
    ids = catalog.get("by_category", {}).get(name, [])
    if not ids:
        print(f"Unknown category: {name}")
        print("Run: python3 browse_queries.py categories")
        return
    em = entry_map(catalog)
    entries = [em[i] for i in ids if i in em]
    entries.sort(key=lambda e: e.get("updated_at") or "", reverse=True)
    print(f"Category '{name}' ({len(entries)}):\n")
    print_entries(entries)


def cmd_products(catalog: dict) -> None:
    counts: dict[str, int] = {}
    for e in catalog.get("queries") or []:
        for p in e.get("products") or ["general"]:
            counts[p] = counts.get(p, 0) + 1
    print("Products:\n")
    for prod, n in sorted(counts.items(), key=lambda x: (-x[1], x[0])):
        print(f"  {prod}: {n}  → by_product/{prod}/")


def cmd_product(catalog: dict, name: str) -> None:
    entries = [e for e in catalog.get("queries") or [] if name in (e.get("products") or [])]
    if not entries:
        print(f"No product bucket: {name}")
        return
    entries.sort(key=lambda e: e.get("updated_at") or "", reverse=True)
    print(f"Product '{name}' ({len(entries)}):\n")
    print_entries(entries)


def cmd_aws(catalog: dict) -> None:
    entries = []
    links = AWS / "links"
    for e in catalog.get("queries") or []:
        link = links / Path(e["file"]).name
        if link.is_symlink() or link.is_file():
            entries.append(e)
    entries.sort(key=lambda x: x.get("updated_at") or "", reverse=True)
    print(f"AWS / operational queries ({len(entries)}):\n")
    print_entries(entries)


def main() -> int:
    parser = argparse.ArgumentParser(description="Browse Redash exports by date / category / product")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("dates", help="List all update dates")
    p_date = sub.add_parser("date", help="List queries for one date YYYY-MM-DD")
    p_date.add_argument("day")

    p_range = sub.add_parser("range", help="List queries between two dates")
    p_range.add_argument("start")
    p_range.add_argument("end")

    sub.add_parser("categories", help="List categories")
    p_cat = sub.add_parser("category", help="List queries in a category")
    p_cat.add_argument("name")

    sub.add_parser("products", help="List product buckets")
    p_prod = sub.add_parser("product", help="List queries for a product")
    p_prod.add_argument("name")

    sub.add_parser("aws", help="Operational / watchdog / scheduled queries")

    args = parser.parse_args()
    catalog = load_catalog()

    if args.cmd == "dates":
        cmd_dates(catalog)
    elif args.cmd == "date":
        datetime.strptime(args.day, "%Y-%m-%d")
        cmd_date(catalog, args.day)
    elif args.cmd == "range":
        datetime.strptime(args.start, "%Y-%m-%d")
        datetime.strptime(args.end, "%Y-%m-%d")
        cmd_date_range(catalog, args.start, args.end)
    elif args.cmd == "categories":
        cmd_categories(catalog)
    elif args.cmd == "category":
        cmd_category(catalog, args.name)
    elif args.cmd == "products":
        cmd_products(catalog)
    elif args.cmd == "product":
        cmd_product(catalog, args.name)
    elif args.cmd == "aws":
        cmd_aws(catalog)

    return 0


if __name__ == "__main__":
    sys.exit(main())
