#!/usr/bin/env python3
"""Build browsable folder views (by date, category, product) via symlinks."""

from __future__ import annotations

import json
import os
import re
import shutil
from pathlib import Path

from paths import AWS, AWS_LINKS, REDASH

BY_DATE = REDASH / "by_date"
BY_CATEGORY = REDASH / "by_category"
BY_PRODUCT = REDASH / "by_product"
AWS_DIR = AWS
AWS_CONFIG = AWS / "config.json"

PRODUCT_RULES: list[tuple[str, re.Pattern[str]]] = [
    ("eq", re.compile(r"\b(equity|eq_|cash segment|order_summary|intraday|delivery)\b", re.I)),
    ("fno", re.compile(r"\b(fno|derivative|drv_|segment\s*=\s*'d')\b", re.I)),
    ("mtf", re.compile(r"\b(mtf|margin)\b", re.I)),
    ("mf", re.compile(r"\b(mutual|mf_|sip|folio|aum|bse_sip)\b", re.I)),
    ("onboarding", re.compile(r"\b(onboard|kyc|esign|ir_ready|funnel)\b", re.I)),
]


def detect_products(name: str, tags: list[str], sql: str, categories: list[str]) -> list[str]:
    blob = f"{name} {' '.join(tags)} {' '.join(categories)} {sql[:2500]}"
    hits = [label for label, pattern in PRODUCT_RULES if pattern.search(blob)]
    if not hits:
        return ["general"]
    if len(hits) == 1:
        return hits
    return ["multi"] + sorted(set(hits))


def load_aws_config() -> dict:
    if AWS_CONFIG.is_file():
        return json.loads(AWS_CONFIG.read_text(encoding="utf-8"))
    return {
        "redash_watchdog_query_ids": [23420],
        "redash_monitoring_tags": ["monitoring", "lk1", "auto-refresh-test"],
        "notes": "Add query IDs or tags; re-run sync_queries.py to refresh aws_scheduled/links/",
    }


def _clear_view_dir(base: Path) -> None:
    if not base.exists():
        return
    for child in base.iterdir():
        if child.is_symlink() or child.is_file():
            child.unlink()
        elif child.is_dir():
            shutil.rmtree(child)


def _symlink(src: Path, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() or dest.is_symlink():
        dest.unlink()
    rel = os.path.relpath(src, dest.parent)
    dest.symlink_to(rel)


def _write_index(folder: Path, lines: list[str]) -> None:
    (folder / "_INDEX.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")


def is_aws_operational(entry: dict, aws_cfg: dict) -> bool:
    if entry.get("schedule"):
        return True
    qid = entry["id"]
    if qid in aws_cfg.get("redash_watchdog_query_ids", []):
        return True
    tag_set = {t.lower() for t in entry.get("tags") or []}
    for t in aws_cfg.get("redash_monitoring_tags", []):
        if t.lower() in tag_set:
            return True
    if "monitoring" in (entry.get("categories") or []) and "lk1" in tag_set:
        return True
    return False


def build_folder_views(entries: list[dict]) -> dict[str, int]:
    """Rebuild by_date, by_category, by_product, aws_scheduled/links from catalog entries."""
    _clear_view_dir(BY_DATE)
    _clear_view_dir(BY_CATEGORY)
    _clear_view_dir(BY_PRODUCT)
    _clear_view_dir(AWS_LINKS)

    aws_cfg = load_aws_config()
    by_product: dict[str, list[int]] = {}
    date_lines: list[str] = ["# Dates (updated_at) — newest first", ""]
    aws_ids: list[int] = []

    for e in entries:
        src = REDASH / e["file"]
        if not src.is_file():
            continue
        basename = src.name

        day = (e.get("updated_at") or "")[:10]
        if day:
            day_dir = BY_DATE / day
            _symlink(src, day_dir / basename)

        for cat in e.get("categories") or ["uncategorized"]:
            _symlink(src, BY_CATEGORY / cat / basename)

        products = e.get("products") or detect_products(
            e.get("name") or "",
            e.get("tags") or [],
            e.get("sql_preview") or "",
            e.get("categories") or [],
        )
        e["products"] = products
        for prod in products:
            by_product.setdefault(prod, []).append(e["id"])
            if prod != "multi":
                _symlink(src, BY_PRODUCT / prod / basename)

        if is_aws_operational(e, aws_cfg):
            aws_ids.append(e["id"])
            _symlink(src, AWS_LINKS / basename)

    # Per-date indexes
    by_date_map: dict[str, list[dict]] = {}
    for e in entries:
        day = (e.get("updated_at") or "")[:10]
        if day:
            by_date_map.setdefault(day, []).append(e)

    for day in sorted(by_date_map, reverse=True):
        items = sorted(by_date_map[day], key=lambda x: x.get("updated_at") or "", reverse=True)
        date_lines.append(f"{day}  ({len(items)} queries)")
        lines = [f"# Queries updated on {day}", f"# Count: {len(items)}", ""]
        for e in items:
            lines.append(f"{e['id']:>6}  {e['name']}")
            lines.append(f"        queries/{Path(e['file']).name}")
            lines.append("")
        _write_index(BY_DATE / day, lines)

    (BY_DATE / "DATES_INDEX.txt").write_text("\n".join(date_lines) + "\n", encoding="utf-8")

    # Per-category indexes
    cat_counts: dict[str, int] = {}
    for e in entries:
        for cat in e.get("categories") or []:
            cat_counts[cat] = cat_counts.get(cat, 0) + 1
    cat_index = ["# Categories", ""]
    for cat, n in sorted(cat_counts.items(), key=lambda x: (-x[1], x[0])):
        cat_index.append(f"{cat}: {n}")
        cat_dir = BY_CATEGORY / cat
        if cat_dir.is_dir():
            items = [e for e in entries if cat in (e.get("categories") or [])]
            items.sort(key=lambda x: x.get("updated_at") or "", reverse=True)
            lines = [f"# {cat} ({n} queries)", ""]
            for e in items:
                lines.append(f"{e['id']:>6}  {(e.get('updated_at') or '')[:10]}  {e['name']}")
            _write_index(cat_dir, lines)
    (BY_CATEGORY / "CATEGORIES_INDEX.txt").write_text("\n".join(cat_index) + "\n", encoding="utf-8")

    # Per-product indexes
    prod_index = ["# Products", ""]
    for prod, ids in sorted(by_product.items(), key=lambda x: (-len(x[1]), x[0])):
        prod_index.append(f"{prod}: {len(ids)}")
        prod_dir = BY_PRODUCT / prod
        if prod_dir.is_dir():
            items = [e for e in entries if prod in (e.get("products") or [])]
            items.sort(key=lambda x: x.get("updated_at") or "", reverse=True)
            lines = [f"# product: {prod} ({len(items)} queries)", ""]
            for e in items:
                lines.append(f"{e['id']:>6}  {(e.get('updated_at') or '')[:10]}  {e['name']}")
            _write_index(prod_dir, lines)
    (BY_PRODUCT / "PRODUCTS_INDEX.txt").write_text("\n".join(prod_index) + "\n", encoding="utf-8")

    aws_manifest = [
        "# AWS / operational Redash queries (symlinks)",
        f"# Count: {len(aws_ids)}",
        "# Sources: Redash schedule, watchdog IDs, monitoring tags (see config.json)",
        "",
    ]
    for e in entries:
        if e["id"] in aws_ids:
            aws_manifest.append(f"{e['id']:>6}  {e['name']}")
    (AWS_LINKS / "_INDEX.txt").write_text("\n".join(aws_manifest) + "\n", encoding="utf-8")

    return {
        "by_date_folders": len(by_date_map),
        "by_category_folders": len(cat_counts),
        "by_product_folders": len(by_product),
        "aws_operational_links": len(aws_ids),
    }


def ensure_aws_config_file() -> None:
    AWS_DIR.mkdir(parents=True, exist_ok=True)
    if not AWS_CONFIG.is_file():
        AWS_CONFIG.write_text(json.dumps(load_aws_config(), indent=2) + "\n", encoding="utf-8")
