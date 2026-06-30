#!/usr/bin/env python3
"""Fetch AWS Redshift scheduled-query metadata and rebuild catalog + console links."""

from __future__ import annotations

import json
import sys
from datetime import datetime

from aws_catalog import build_aws_catalog
from aws_console_urls import AWS_REGION, NAV_STEPS_SHORT, query_editor_url, schedule_detail_url, schedule_list_url
from redshift_client import run_query

from paths import AWS, AWS_CATALOG

STATUS_PATH = AWS / "redshift_status.json"
LINKS_PATH = AWS / "console_links.txt"

SQL_JOBS = """
SELECT
    TRIM(job_name) AS job_name,
    last_status,
    last_alert_at,
    updated_at
FROM analytics_team.scheduled_query_alert_state
ORDER BY job_name
"""


def classify_status(job: dict) -> str:
    if job.get("last_status") == "OK":
        return "enabled"
    if job.get("last_status") == "FAILED":
        return "disabled"
    return "enabled"


def main() -> int:
    print("Fetching AWS scheduled jobs from Redshift…")
    jobs_df = run_query(SQL_JOBS)
    print(f"  {len(jobs_df)} jobs in scheduled_query_alert_state")

    synced_at = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    entries: list[dict] = []
    link_lines: list[str] = []

    for row in jobs_df.to_dict(orient="records"):
        job_name = row["job_name"]
        status = classify_status(row)
        console_url = schedule_detail_url(job_name, AWS_REGION)
        entries.append(
            {
                "name": job_name,
                "status": status,
                "last_status": row.get("last_status"),
                "updated_at": str(row.get("updated_at") or ""),
                "last_alert_at": str(row.get("last_alert_at") or ""),
                "console_url": console_url,
            }
        )
        link_lines.append(f"{status:8}  {job_name}\n          {console_url}")

    AWS.mkdir(parents=True, exist_ok=True)
    STATUS_PATH.write_text(
        json.dumps({"synced_at": synced_at, "jobs": entries}, indent=2, ensure_ascii=False),
        encoding="utf-8",
    )

    LINKS_PATH.write_text(
        "\n".join(
            [
                "# AWS Redshift scheduled queries — console deep links",
                f"# synced: {synced_at}",
                "# Log in via AWS SSO in your browser, then open any URL below.",
                "",
                *link_lines,
                "",
            ]
        ),
        encoding="utf-8",
    )

    catalog = build_aws_catalog(write=True)
    print(f"\nSaved AWS catalog ({catalog['total']} jobs, {catalog['sql_count']} with SQL in aws/sql/)")
    print(f"  catalog : {AWS_CATALOG}")
    print(f"  status  : {STATUS_PATH}")
    print(f"  links   : {LINKS_PATH}")
    print(f"  console : {schedule_list_url()}")
    print(f"  editor  : {query_editor_url()}")
    print(f"  nav     : {NAV_STEPS_SHORT.strip()}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
