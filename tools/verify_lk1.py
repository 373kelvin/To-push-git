#!/usr/bin/env python3
"""Verify lk1 schedules: AWS catalog + Redash + optional AWS console search."""

from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

from paths import AWS, REDASH_CATALOG

TERM = (sys.argv[1] if len(sys.argv) > 1 else "lk1").lower()
OUT = AWS / "search_results" / f"{TERM.replace('_', '-')}-verify.txt"


def aws_catalog_matches() -> list[dict]:
    cat = json.loads((AWS / "catalog.json").read_text())
    out = []
    for j in cat.get("jobs") or []:
        if TERM in j.get("name", "").lower() or TERM in j.get("id", "").lower():
            out.append(j)
    return out


def redash_matches() -> list[dict]:
    cat = json.loads((REDASH_CATALOG / "index.json").read_text())
    out = []
    for q in cat.get("queries") or []:
        blob = " ".join(
            str(q.get(k, "")) for k in ("name", "slug", "description", "search_text", "tags", "categories")
        ).lower()
        if TERM in blob:
            out.append(
                {
                    "id": q.get("id"),
                    "name": q.get("name"),
                    "file": q.get("file"),
                    "is_major": q.get("is_major"),
                }
            )
    return out


def main() -> None:
    aws = aws_catalog_matches()
    redash = redash_matches()

    lines = [
        f"LK1 verification — search term: {TERM!r}",
        "=" * 60,
        "",
        f"AWS scheduled (local catalog.json): {len(aws)} match(es)",
    ]
    for j in aws:
        lines.append(f"  • {j['name']}")
        lines.append(f"    status: {j.get('status')}  sql_available: {j.get('sql_available')}")
        lines.append(f"    {j.get('console_url')}")

    lines += ["", f"Redash queries (local index): {len(redash)} match(es)"]
    for q in redash[:25]:
        lines.append(f"  • [{q['id']}] {q['name']}")
    if len(redash) > 25:
        lines.append(f"  … and {len(redash) - 25} more")

    lines += [
        "",
        "AWS console search (live):",
        f"  python3 search_aws_schedules.py {TERM} --sql",
        "",
    ]

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    print(f"\nSaved: {OUT}")

    # run live search if requested
    if "--live" in sys.argv:
        subprocess.run(
            [sys.executable, str(Path(__file__).parent / "search_aws_schedules.py"), TERM, "--sql"],
            check=False,
        )


if __name__ == "__main__":
    main()
