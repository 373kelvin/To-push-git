"""Build AWS scheduled-query catalog from schedule_list + sql/ + Redshift metadata."""

from __future__ import annotations

import hashlib
import json
import re
from datetime import datetime
from pathlib import Path

from aws_console_urls import AWS_REGION, BASE, schedule_detail_url
from aws_schedules_panel import slugify
from paths import AWS, AWS_CATALOG, AWS_SCHEDULE_LIST, AWS_SQL

JOB_NAME_RE = re.compile(r"^-- job_name:\s*(.+)$", re.M)


def sql_file_id(name: str) -> str:
    base = slugify(name)
    tag = hashlib.md5(name.encode()).hexdigest()[:6]
    return f"{base}--{tag}"


def normalize_console_url(job: dict) -> str:
    raw = (job.get("console_url") or "").strip()
    name = job["name"]
    if raw.startswith("http"):
        return raw
    if raw.startswith("#/"):
        return BASE + raw
    return schedule_detail_url(name, AWS_REGION)


def scan_sql_files(sql_dir: Path) -> dict[str, str]:
    """Map job_name → relative path under aws/ (e.g. sql/foo--abc123.sql)."""
    by_name: dict[str, str] = {}
    if not sql_dir.is_dir():
        return by_name
    for path in sql_dir.glob("*.sql"):
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        match = JOB_NAME_RE.search(text)
        if not match:
            continue
        by_name[match.group(1).strip()] = f"sql/{path.name}"
    return by_name


def load_status_metadata() -> dict[str, dict]:
    """job_name → status fields from redshift_status.json or legacy catalog.json."""
    if (AWS / "redshift_status.json").is_file():
        try:
            raw = json.loads((AWS / "redshift_status.json").read_text(encoding="utf-8"))
            return {(j.get("name") or "").strip(): j for j in raw.get("jobs") or [] if j.get("name")}
        except (json.JSONDecodeError, OSError):
            pass
    if not AWS_CATALOG.is_file():
        return {}
    try:
        raw = json.loads(AWS_CATALOG.read_text(encoding="utf-8"))
    except (json.JSONDecodeError, OSError):
        return {}
    out: dict[str, dict] = {}
    for job in raw.get("jobs") or []:
        name = (job.get("name") or "").strip()
        if name:
            out[name] = job
    return out


def load_schedule_jobs() -> list[dict]:
    if not AWS_SCHEDULE_LIST.is_file():
        return []
    raw = json.loads(AWS_SCHEDULE_LIST.read_text(encoding="utf-8"))
    return list(raw.get("jobs") or [])


def build_aws_catalog(*, write: bool = False) -> dict:
    sql_by_name = scan_sql_files(AWS_SQL)
    status_by_name = load_status_metadata()
    schedule_jobs = load_schedule_jobs()

    jobs: list[dict] = []
    seen_names: set[str] = set()

    for job in schedule_jobs:
        name = job["name"]
        if name in seen_names:
            continue
        seen_names.add(name)
        meta = status_by_name.get(name, {})
        rel = sql_by_name.get(name, "")
        sql_path = AWS / rel if rel else None
        sql_available = bool(rel and sql_path and sql_path.is_file())
        jobs.append(
            {
                "id": sql_file_id(name),
                "name": name,
                "status": meta.get("status") or "enabled",
                "last_status": meta.get("last_status"),
                "updated_at": meta.get("updated_at") or "",
                "last_run": meta.get("last_run"),
                "last_alert_at": meta.get("last_alert_at"),
                "console_url": normalize_console_url(job),
                "file": rel,
                "sql_available": sql_available,
            }
        )

    # Jobs in Redshift catalog but missing from console list (older schedules).
    for name, meta in status_by_name.items():
        if name in seen_names:
            continue
        rel = sql_by_name.get(name, "")
        sql_path = AWS / rel if rel else None
        sql_available = bool(rel and sql_path and sql_path.is_file())
        jobs.append(
            {
                "id": meta.get("id") or sql_file_id(name),
                "name": name,
                "status": meta.get("status") or "enabled",
                "last_status": meta.get("last_status"),
                "updated_at": meta.get("updated_at") or "",
                "last_run": meta.get("last_run"),
                "last_alert_at": meta.get("last_alert_at"),
                "console_url": meta.get("console_url") or schedule_detail_url(name, AWS_REGION),
                "file": rel,
                "sql_available": sql_available,
            }
        )

    jobs.sort(key=lambda j: (j.get("name") or "").lower())
    enabled_n = sum(1 for j in jobs if j.get("status") == "enabled")
    sql_n = sum(1 for j in jobs if j.get("sql_available"))

    catalog = {
        "synced_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "source": "schedule_list.json + aws/sql/",
        "aws_region": AWS_REGION,
        "note": f"{sql_n} jobs with real SQL in aws/sql/; open console_url for the rest.",
        "total": len(jobs),
        "enabled_count": enabled_n,
        "disabled_count": len(jobs) - enabled_n,
        "sql_count": sql_n,
        "jobs": jobs,
    }

    if write:
        AWS.mkdir(parents=True, exist_ok=True)
        AWS_CATALOG.write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")

    return catalog


def aws_file_path(job: dict) -> Path:
    rel = (job.get("file") or "").strip()
    if not rel:
        fid = job.get("id") or ""
        guess = AWS_SQL / f"{fid}.sql"
        if guess.is_file():
            return guess
        return AWS_SQL / f"{fid}.sql"
    if rel.startswith("aws/"):
        rel = rel[4:]
    return AWS / rel


if __name__ == "__main__":
    import sys

    cat = build_aws_catalog(write=True)
    print(f"catalog.json — {cat['total']} jobs, {cat['sql_count']} with SQL in aws/sql/")
    sys.exit(0)
