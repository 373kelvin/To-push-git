"""Single source of truth for pratham-data-hub folder layout."""

from __future__ import annotations

from pathlib import Path

HUB = Path(__file__).resolve().parent.parent
REDASH = HUB / "redash"
JUPYTER = HUB / "jupyter"
AWS = HUB / "aws"
TOOLS = HUB / "tools"

REDASH_QUERIES = REDASH / "queries"
REDASH_CATALOG = REDASH / "catalog"
AWS_SQL = AWS / "sql"
AWS_SCHEDULE_LIST = AWS / "schedule_list.json"
AWS_CATALOG = AWS / "catalog.json"
AWS_LINKS = AWS / "links"
DASHBOARD_DIR = TOOLS / "dashboard"
JUPYTER_CATALOG = JUPYTER / "catalog"
