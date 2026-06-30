#!/usr/bin/env python3
"""Pull all Redash queries owned by you and rebuild the local catalog."""

from __future__ import annotations

import json
import os
import re
import sys
from datetime import datetime
from pathlib import Path

import requests

from importance import save_importance_artifacts, score_entries
from layout import build_folder_views, detect_products, ensure_aws_config_file

from paths import REDASH

QUERIES_DIR = REDASH / "queries"
CATALOG_DIR = REDASH / "catalog"
ENV_PATH = Path.home() / ".cursor" / "redash.env"

CATEGORY_RULES: list[tuple[str, re.Pattern[str]]] = [
    ("onboarding", re.compile(r"\b(onboard|ob_|kyc|esign|ir_ready|aof)\b", re.I)),
    ("funnel", re.compile(r"\b(funnel|conversion|drop.?off|stage)\b", re.I)),
    ("retention", re.compile(r"\b(retention|churn|winback|cohort)\b", re.I)),
    ("lk1_ob_data_prep", re.compile(r"\b(lk1|ob_data_prep|ob data prep)\b", re.I)),
    ("pdp_alt_base", re.compile(r"\b(pdp|alt.?base|alt_base)\b", re.I)),
    ("mtf", re.compile(r"\b(mtf|margin)\b", re.I)),
    ("mf", re.compile(r"\b(mf_|mutual|sip|folio|aum)\b", re.I)),
    ("eq_trading", re.compile(r"\b(eq_|equity|order_summary|brokerage|fno|derivative)\b", re.I)),
    ("monitoring", re.compile(r"\b(monitor|health|watchdog|job_log|refresh)\b", re.I)),
    ("payments", re.compile(r"\b(payment|payout|mandate|fms_txn)\b", re.I)),
]


def load_env() -> tuple[str, str]:
    if not ENV_PATH.is_file():
        raise RuntimeError(
            f"Missing {ENV_PATH}. Copy redash.env.example and add REDASH_URL + REDASH_API_KEY."
        )
    for line in ENV_PATH.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, _, value = line.partition("=")
        key, value = key.strip(), value.strip().strip('"').strip("'")
        if key and key not in os.environ:
            os.environ[key] = value
    base_url = os.environ.get("REDASH_URL", "").rstrip("/")
    api_key = os.environ.get("REDASH_API_KEY", "")
    if not base_url or not api_key:
        raise RuntimeError("REDASH_URL and REDASH_API_KEY required")
    return base_url, api_key


def slugify(name: str, max_len: int = 70) -> str:
    slug = re.sub(r"[^\w\s-]", "", name.lower())
    slug = re.sub(r"[\s_]+", "-", slug).strip("-")
    return (slug[:max_len] or "query").rstrip("-")


def fetch_paginated(base_url: str, headers: dict, path: str, page_size: int = 250) -> list[dict]:
    page = 1
    results: list[dict] = []
    while True:
        resp = requests.get(
            f"{base_url}{path}",
            headers=headers,
            params={"page": page, "page_size": page_size},
            timeout=120,
        )
        resp.raise_for_status()
        payload = resp.json()
        if isinstance(payload, list):
            return payload
        batch = payload.get("results") or []
        results.extend(batch)
        if len(batch) < page_size:
            break
        page += 1
    return results


def detect_categories(name: str, tags: list[str], sql: str) -> list[str]:
    blob = f"{name} {' '.join(tags)} {sql[:2000]}"
    cats = [label for label, pattern in CATEGORY_RULES if pattern.search(blob)]
    return cats or ["uncategorized"]


def sql_header(meta: dict, categories: list[str]) -> str:
    lines = [
        "-- Redash query export",
        f"-- id: {meta['id']}",
        f"-- name: {meta['name']}",
        f"-- created_at: {meta.get('created_at', '')}",
        f"-- updated_at: {meta.get('updated_at', '')}",
        f"-- tags: {', '.join(meta.get('tags') or []) or '(none)'}",
        f"-- categories: {', '.join(categories)}",
        f"-- is_draft: {meta.get('is_draft')}",
        f"-- is_archived: {meta.get('is_archived')}",
        f"-- data_source_id: {meta.get('data_source_id')}",
    ]
    if meta.get("description"):
        lines.append(f"-- description: {meta['description']}")
    if meta.get("schedule"):
        lines.append(f"-- schedule: {json.dumps(meta['schedule'])}")
    if meta.get("options", {}).get("parameters"):
        params = [p.get("name") for p in meta["options"]["parameters"] if p.get("name")]
        if params:
            lines.append(f"-- parameters: {', '.join(params)}")
    lines.append("")
    return "\n".join(lines)


def build_search_text(meta: dict, sql: str) -> str:
    parts = [
        meta.get("name") or "",
        meta.get("description") or "",
        " ".join(meta.get("tags") or []),
        sql[:4000],
    ]
    return re.sub(r"\s+", " ", " ".join(parts)).lower()


def apply_importance_scoring(entries: list[dict]) -> dict:
    entries, meta = score_entries(entries)
    save_importance_artifacts(entries, meta, CATALOG_DIR)
    return meta


def slim_catalog_entry(e: dict) -> dict:
    skip = {"sql_full", "sql_preview", "_norm_name"}
    return {k: v for k, v in e.items() if k not in skip}


def build_graph(
    entries: list[dict],
    by_date: dict[str, list[int]],
    by_category: dict[str, list[int]],
) -> dict:
    """Lightweight graph for navigation — like Redash search + sidebar groupings."""
    nodes = []
    edges = []

    for e in entries:
        nodes.append(
            {
                "id": f"query:{e['id']}",
                "type": "query",
                "label": e["name"],
                "updated_at": e.get("updated_at"),
                "file": e["file"],
                "is_major": e.get("is_major", False),
                "importance_tier": e.get("importance_tier"),
                "importance_score": e.get("importance_raw"),
                "importance_pct": e.get("importance_pct"),
            }
        )
        for cat in e.get("categories") or []:
            edges.append({"from": f"query:{e['id']}", "to": f"category:{cat}", "type": "in_category"})
        day = (e.get("updated_at") or "")[:10]
        if day:
            edges.append({"from": f"query:{e['id']}", "to": f"date:{day}", "type": "updated_on"})

    for cat, ids in by_category.items():
        nodes.append({"id": f"category:{cat}", "type": "category", "label": cat, "count": len(ids)})
    for day, ids in by_date.items():
        nodes.append({"id": f"date:{day}", "type": "date", "label": day, "count": len(ids)})

    return {
        "description": "Query → category and query → date edges for fast lookup",
        "nodes": nodes,
        "edges": edges,
    }


def write_top_tier_context(entries: list[dict], synced_at: str, imp_meta: dict) -> None:
    top = [e for e in entries if e.get("importance_tier") in ("P1", "P2")]
    top.sort(key=lambda e: (-(e.get("importance_pct") or 0), e.get("updated_at") or ""), reverse=False)

    out_path = REDASH / "MAJOR_QUERIES_AI_CONTEXT.txt"
    chunks: list[str] = [
        "PRATHAM REDASH — TOP TIER QUERIES (P1 critical + P2 high)",
        f"Generated: {synced_at}",
        f"Included: {len(top)} of {len(entries)} queries",
        "",
        "Scoring (no runtime): Redash recent hits, update recency, SQL length,",
        "duplicate name clusters, favorite, schedule. Tier = percentile bell curve.",
        "",
        f"Tier counts: {imp_meta.get('tier_counts', {})}",
        "",
        "=" * 80,
    ]

    for e in top:
        sql_body = e.get("sql_full") or e.get("sql_preview") or ""
        chunks.extend(
            [
                "",
                f"QUERY ID: {e['id']}",
                f"NAME: {e['name']}",
                f"TIER: {e.get('importance_tier')} ({e.get('importance_label')})",
                f"SCORE: {e.get('importance_raw')}  PERCENTILE: {e.get('importance_pct')}",
                f"SIGNALS: {', '.join(e.get('importance_signals') or [])}",
                f"NAME CLUSTER SIZE: {e.get('name_cluster_size', 1)}",
                f"UPDATED: {e['updated_at']}",
                f"TAGS: {', '.join(e.get('tags') or []) or '(none)'}",
                f"CATEGORIES: {', '.join(e.get('categories') or [])}",
                f"FILE: {e['file']}",
                f"RECENT ACCESS RANK: {e.get('recent_access_rank', 'n/a')}",
                "-" * 40,
                sql_body,
                "=" * 80,
            ]
        )

    out_path.write_text("\n".join(chunks), encoding="utf-8")


def main() -> int:
    base_url, api_key = load_env()
    headers = {"Authorization": f"Key {api_key}"}

    print("Fetching your queries from Redash...")
    my_queries = fetch_paginated(base_url, headers, "/api/queries/my")
    print(f"  Found {len(my_queries)} queries")

    print("Fetching recently accessed queries...")
    recent = fetch_paginated(base_url, headers, "/api/queries/recent")
    recent_rank = {q["id"]: idx + 1 for idx, q in enumerate(recent)}
    print(f"  Found {len(recent)} recent entries")

    QUERIES_DIR.mkdir(parents=True, exist_ok=True)
    CATALOG_DIR.mkdir(parents=True, exist_ok=True)

    # Clear old sql exports (regenerated each sync)
    for old in QUERIES_DIR.glob("*.sql"):
        old.unlink()

    synced_at = datetime.now().strftime("%Y-%m-%d %H:%M:%S %Z")
    entries: list[dict] = []

    for meta in my_queries:
        qid = meta["id"]
        name = meta.get("name") or f"query-{qid}"
        sql = meta.get("query") or ""
        updated = (meta.get("updated_at") or meta.get("created_at") or "")[:10]
        categories = detect_categories(name, meta.get("tags") or [], sql)
        filename = f"{updated}__{qid}__{slugify(name)}.sql"
        scheduled = bool(meta.get("schedule"))
        target_dir = QUERIES_DIR
        rel_file = f"queries/{filename}"
        file_path = target_dir / filename

        content = sql_header(meta, categories) + sql.strip() + "\n"
        file_path.write_text(content, encoding="utf-8")

        entry = {
            "id": qid,
            "name": name,
            "slug": slugify(name),
            "file": rel_file,
            "created_at": meta.get("created_at"),
            "updated_at": meta.get("updated_at"),
            "tags": meta.get("tags") or [],
            "description": meta.get("description"),
            "is_draft": meta.get("is_draft", False),
            "is_archived": meta.get("is_archived", False),
            "is_favorite": meta.get("is_favorite", False),
            "data_source_id": meta.get("data_source_id"),
            "schedule": meta.get("schedule"),
            "runtime": meta.get("runtime"),
            "categories": categories,
            "products": detect_products(name, meta.get("tags") or [], sql, categories),
            "search_text": build_search_text(meta, sql),
            "recent_access_rank": recent_rank.get(qid),
            "sql_lines": sql.count("\n") + 1,
            "sql_preview": sql[:6000],
            "sql_full": sql,
        }
        entries.append(entry)

    imp_meta = apply_importance_scoring(entries)

    # Sort new → old by updated_at
    entries.sort(key=lambda e: e.get("updated_at") or "", reverse=True)

    by_date: dict[str, list[int]] = {}
    by_category: dict[str, list[int]] = {}
    by_product: dict[str, list[int]] = {}
    by_tier: dict[str, list[int]] = {}
    scheduled_ids: list[int] = []

    for e in entries:
        day = (e.get("updated_at") or "")[:10]
        by_date.setdefault(day, []).append(e["id"])
        for cat in e["categories"]:
            by_category.setdefault(cat, []).append(e["id"])
        for prod in e.get("products") or []:
            by_product.setdefault(prod, []).append(e["id"])
        by_tier.setdefault(e.get("importance_tier", "P4"), []).append(e["id"])
        if e.get("schedule"):
            scheduled_ids.append(e["id"])

    catalog_entries = [slim_catalog_entry(e) for e in entries]

    catalog = {
        "synced_at": synced_at,
        "redash_url": base_url,
        "total_queries": len(entries),
        "sort_default": "updated_at_desc",
        "importance": imp_meta,
        "queries": catalog_entries,
        "by_date": dict(sorted(by_date.items(), reverse=True)),
        "by_category": {k: by_category[k] for k in sorted(by_category)},
        "by_product": {k: by_product[k] for k in sorted(by_product)},
        "by_tier": {k: by_tier[k] for k in sorted(by_tier)},
        "scheduled_ids": scheduled_ids,
        "recent_query_ids": [q["id"] for q in recent[:100]],
    }

    index_path = CATALOG_DIR / "index.json"
    index_path.write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")

    # Lightweight search tokens for quick grep-style lookup
    search_index = [
        {
            "id": e["id"],
            "name": e["name"],
            "file": e["file"],
            "updated_at": e["updated_at"],
            "categories": e["categories"],
            "tags": e["tags"],
        }
        for e in entries
    ]
    (CATALOG_DIR / "search_index.json").write_text(
        json.dumps(search_index, indent=2, ensure_ascii=False), encoding="utf-8"
    )

    write_top_tier_context(entries, synced_at, imp_meta)

    # Plain-text manifest: filenames newest → oldest (for Finder/terminal browsing)
    ordered_files = [e["file"] for e in entries]
    (REDASH / "queries_ORDERED_NEW_TO_OLD.txt").write_text(
        "\n".join(ordered_files) + "\n", encoding="utf-8"
    )

    graph = build_graph(entries, catalog["by_date"], catalog["by_category"])
    (CATALOG_DIR / "graph.json").write_text(
        json.dumps(graph, indent=2, ensure_ascii=False), encoding="utf-8"
    )

    ensure_aws_config_file()
    view_stats = build_folder_views(entries)

    print(f"\nExported {len(entries)} queries")
    print(f"  queries/         : {len(list(QUERIES_DIR.glob('*.sql')))} files (new→old by date prefix)")
    print(f"  by_date/         : {view_stats['by_date_folders']} date folders")
    print(f"  by_category/     : {view_stats['by_category_folders']} category folders")
    print(f"  by_product/      : {view_stats['by_product_folders']} product folders")
    print(f"  aws_scheduled/   : {view_stats['aws_operational_links']} operational links")
    print(f"  catalog/index.json")
    print(f"  importance tiers : {imp_meta.get('tier_counts', {})}")
    print(f"  MAJOR_QUERIES_AI_CONTEXT.txt (P1+P2 only)")
    return 0


def rescore_only() -> int:
    """Recompute importance tiers from existing catalog (no Redash API)."""
    if not (CATALOG_DIR / "index.json").is_file():
        print("Run sync first.", file=sys.stderr)
        return 1
    catalog = json.loads((CATALOG_DIR / "index.json").read_text(encoding="utf-8"))
    entries = [dict(e) for e in catalog.get("queries") or []]
    imp_meta = apply_importance_scoring(entries)
    by_tier: dict[str, list[int]] = {}
    for e in entries:
        by_tier.setdefault(e.get("importance_tier", "P4"), []).append(e["id"])
    catalog["queries"] = [slim_catalog_entry(e) for e in entries]
    catalog["importance"] = imp_meta
    catalog["by_tier"] = {k: by_tier[k] for k in sorted(by_tier)}
    (CATALOG_DIR / "index.json").write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")
    write_top_tier_context(entries, catalog.get("synced_at", "rescore"), imp_meta)
    print("Rescored importance tiers:", imp_meta.get("tier_counts"))
    return 0


def rebuild_layout_only() -> int:
    """Rebuild folder views + major context from existing catalog (no API call)."""
    if not (CATALOG_DIR / "index.json").is_file():
        print("Run sync first.", file=sys.stderr)
        return 1
    catalog = json.loads((CATALOG_DIR / "index.json").read_text(encoding="utf-8"))
    entries = []
    for e in catalog.get("queries") or []:
        path = REDASH / e["file"]
        sql = ""
        if path.is_file():
            text = path.read_text(encoding="utf-8")
            sql = re.sub(r"^--.*\n", "", text, flags=re.M)
        row = dict(e)
        row["sql_full"] = sql
        row["sql_preview"] = sql[:6000]
        if "products" not in row:
            row["products"] = detect_products(
                row.get("name") or "", row.get("tags") or [], sql, row.get("categories") or []
            )
        entries.append(row)
    synced_at = catalog.get("synced_at", "rebuild")
    imp_meta = catalog.get("importance") or {}
    write_top_tier_context(entries, synced_at, imp_meta)
    ensure_aws_config_file()
    stats = build_folder_views(entries)

    by_product: dict[str, list[int]] = {}
    for e in entries:
        for prod in e.get("products") or []:
            by_product.setdefault(prod, []).append(e["id"])
    catalog["queries"] = [{k: v for k, v in e.items() if k not in ("sql_full", "sql_preview")} for e in entries]
    catalog["by_product"] = {k: by_product[k] for k in sorted(by_product)}
    (CATALOG_DIR / "index.json").write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")

    print("Rebuilt layout:", stats)
    return 0


if __name__ == "__main__":
    if "--layout-only" in sys.argv:
        sys.exit(rebuild_layout_only())
    if "--score-only" in sys.argv:
        sys.exit(rescore_only())
    sys.exit(main())
