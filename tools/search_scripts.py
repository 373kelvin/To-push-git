#!/usr/bin/env python3
"""Search local Jupyter exports — name, folder, notebook code, .py text."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

from paths import JUPYTER, REDASH

ROOT = JUPYTER
INDEX = JUPYTER / "catalog" / "index.json"


def load() -> dict:
    if not INDEX.is_file():
        print("Run: python3 build_index.py", file=sys.stderr)
        sys.exit(1)
    return json.loads(INDEX.read_text(encoding="utf-8"))


def score(q: str, e: dict) -> int:
    if not q:
        return 0
    ql = q.lower()
    s = 0
    name = (e.get("name") or "").lower()
    local = (e.get("local") or "").lower()
    folder = (e.get("folder") or "").lower()
    if ql in name:
        s += 100
    if name.startswith(ql):
        s += 40
    if ql in local:
        s += 60
    if ql in folder:
        s += 50
    if ql in (e.get("search_text") or ""):
        s += 15 + (e.get("search_text") or "").count(ql)
    return s


def main() -> int:
    p = argparse.ArgumentParser(description="Search PRATHAM Jupyter scripts")
    p.add_argument("query", nargs="?", default="", help="Search term")
    p.add_argument("--folder", help="Top folder e.g. automate, query runner")
    p.add_argument("--kind", choices=["notebook", "python", "data", "file", "image"])
    p.add_argument("--limit", type=int, default=30)
    p.add_argument("--open", action="store_true", help="Open top hit in Cursor/default app")
    p.add_argument("--jupyter", action="store_true", help="Open top hit on Jupyter (Chrome)")
    args = p.parse_args()

    cat = load()
    items = list(cat.get("entries") or [])
    if args.folder:
        items = [e for e in items if e.get("folder") == args.folder]
    if args.kind:
        items = [e for e in items if e.get("kind") == args.kind]

    q = args.query.strip()
    if q:
        scored = [(score(q, e), e) for e in items]
        scored = [(s, e) for s, e in scored if s > 0]
        scored.sort(key=lambda x: (-x[0], x[1].get("modified_at", ""), x[1].get("name", "")))
        items = [e for _, e in scored]
    else:
        items.sort(key=lambda e: (e.get("folder", ""), e.get("name", "").lower()))

    items = items[: args.limit]
    if not items:
        print("No matches.")
        return 0

    for e in items:
        print(f"{e['kind']:8}  {e['folder']}/{e['name']}")
        print(f"          {e['local']}")
        if args.query:
            print(f"          jupyter: {e.get('jupyter_open', '')}")
        print()

    if args.open and items:
        path = ROOT / items[0]["local"]
        subprocess.run(["open", str(path)], check=False)
    if args.jupyter and items:
        subprocess.run(["open", "-a", "Google Chrome", items[0].get("jupyter_open", "")], check=False)
    return 0


if __name__ == "__main__":
    sys.exit(main())
