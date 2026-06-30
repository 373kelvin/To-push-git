"""AWS Redshift console URLs — cluster Schedules tab (analytics-prod-bi)."""

from __future__ import annotations

from urllib.parse import quote

AWS_REGION = "ap-south-1"
CLUSTER = "analytics-prod-bi"
BASE = f"https://{AWS_REGION}.console.aws.amazon.com/redshiftv2/home?region={AWS_REGION}"

# Direct link — Scheduled queries (193+) on cluster page; wait for list to load
SCHEDULES_LIST_URL = (
    f"{BASE}#/cluster-details?cluster={CLUSTER}&tab=schedules"
)

NAV_STEPS = """
On the cluster page (analytics-prod-bi → Schedules tab):
  1. SSO login if asked
  2. Find "Scheduled queries (193+)" section
  3. Wait for the placeholder to finish — all query rows will appear
  4. Scroll down if needed until every schedule is visible
"""

NAV_STEPS_SHORT = (
    f"cluster {CLUSTER} → Schedules tab → wait for Scheduled queries (193+) to load"
)


def schedule_list_url(region: str = AWS_REGION, cluster: str = CLUSTER) -> str:
    return (
        f"https://{region}.console.aws.amazon.com/redshiftv2/home"
        f"?region={region}#/cluster-details?cluster={cluster}&tab=schedules"
    )


def query_editor_url(region: str = AWS_REGION) -> str:
    return f"https://{region}.console.aws.amazon.com/redshiftv2/home?region={region}#/query-editor"


def schedule_detail_url(job_name: str, region: str = AWS_REGION) -> str:
    sched = quote(job_name.strip(), safe="-_.")
    return (
        f"https://{region}.console.aws.amazon.com/redshiftv2/home"
        f"?region={region}#/schedule-query-details?schedule={sched}"
    )
