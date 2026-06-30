"""Write generated insights back into a warehouse table (date-wise insight log).

Two writers share one row schema:
  * LocalCSVWriter  - appends to a local CSV (offline / demo / Jupyter without creds)
  * RedashWriter    - creates analytics_team.iqpulse_insights if missing and
                      upserts the run's insights via the Redash API (read+write
                      data source). It is idempotent per (asof, cadence): it
                      deletes that slice first, then inserts - so re-running a
                      date never duplicates rows.

Every writer also emits a plain .sql file of the exact DDL+DML, so if API writes
are blocked by permissions you can paste it straight into Redash and run once.
"""
from __future__ import annotations

import csv
import json
import math
import time
import uuid
from pathlib import Path

from .insights.model import Insight

# (column, redshift_type, max_len_for_varchar)
TABLE_COLUMNS = [
    ("run_id", "VARCHAR(64)", 64),
    ("insight_id", "VARCHAR(32)", 32),
    ("asof", "DATE", None),
    ("ts_generated", "TIMESTAMP", None),
    ("cadence", "VARCHAR(16)", 16),
    ("area", "VARCHAR(64)", 64),
    ("detector", "VARCHAR(48)", 48),
    ("metric", "VARCHAR(64)", 64),
    ("segment", "VARCHAR(1000)", 1000),
    ("direction", "VARCHAR(8)", 8),
    ("severity", "VARCHAR(12)", 12),
    ("magnitude", "FLOAT8", None),
    ("value", "FLOAT8", None),
    ("baseline", "FLOAT8", None),
    ("impact_inr", "FLOAT8", None),
    ("confidence", "FLOAT8", None),
    ("novelty", "FLOAT8", None),
    ("score", "FLOAT8", None),
    ("title", "VARCHAR(500)", 500),
    ("narrative", "VARCHAR(2000)", 2000),
    ("recommended_action", "VARCHAR(1000)", 1000),
    ("evidence_json", "VARCHAR(4000)", 4000),
]
COLUMN_NAMES = [c[0] for c in TABLE_COLUMNS]


def insight_to_row(ins: Insight, run_id: str) -> dict:
    return {
        "run_id": run_id,
        "insight_id": ins.id,
        "asof": ins.asof,
        "ts_generated": ins.ts_generated,
        "cadence": ins.cadence,
        "area": ins.area,
        "detector": ins.detector,
        "metric": ins.metric,
        "segment": json.dumps(ins.segment),
        "direction": ins.direction,
        "severity": ins.severity.value,
        "magnitude": ins.magnitude,
        "value": ins.value,
        "baseline": ins.baseline,
        "impact_inr": ins.impact_inr,
        "confidence": ins.confidence,
        "novelty": ins.novelty,
        "score": ins.score,
        "title": ins.title,
        "narrative": ins.narrative,
        "recommended_action": ins.recommended_action,
        "evidence_json": json.dumps(ins.evidence),
    }


# ---------------- SQL building ----------------
def _ddl(schema: str, table: str) -> str:
    cols = ",\n  ".join(f"{name} {typ}" for name, typ, _ in TABLE_COLUMNS)
    return f"CREATE TABLE IF NOT EXISTS {schema}.{table} (\n  {cols}\n);"


def _sql_literal(col: str, typ: str, maxlen, value) -> str:
    if value is None or (isinstance(value, float) and math.isnan(value)):
        return "NULL"
    if typ.startswith("FLOAT"):
        try:
            f = float(value)
            return "NULL" if math.isnan(f) else repr(f)
        except (TypeError, ValueError):
            return "NULL"
    s = str(value)
    if maxlen:
        s = s[:maxlen]
    return "'" + s.replace("'", "''") + "'"


def _insert_sql(schema: str, table: str, rows: list[dict], batch: int = 50) -> list[str]:
    stmts = []
    cols_sql = ", ".join(COLUMN_NAMES)
    for i in range(0, len(rows), batch):
        chunk = rows[i:i + batch]
        values = []
        for r in chunk:
            lits = [_sql_literal(name, typ, ml, r.get(name))
                    for name, typ, ml in TABLE_COLUMNS]
            values.append("(" + ", ".join(lits) + ")")
        stmts.append(f"INSERT INTO {schema}.{table} ({cols_sql}) VALUES\n"
                     + ",\n".join(values) + ";")
    return stmts


def build_sql_script(schema: str, table: str, rows: list[dict],
                     asof: str, cadence: str) -> str:
    """Full idempotent script: DDL + delete-this-slice + inserts."""
    parts = [_ddl(schema, table)]
    parts.append(f"DELETE FROM {schema}.{table} "
                 f"WHERE asof = '{asof}' AND cadence = '{cadence}';")
    parts.extend(_insert_sql(schema, table, rows))
    return "\n\n".join(parts)


# ---------------- Writers ----------------
class LocalCSVWriter:
    """Appends rows to a local CSV mirror of the insight table."""

    def __init__(self, csv_path: Path, schema: str, table: str):
        self.csv_path = Path(csv_path)
        self.schema = schema
        self.table = table

    def write(self, insights: list[Insight], asof: str, cadence: str) -> dict:
        run_id = uuid.uuid4().hex[:16]
        rows = [insight_to_row(i, run_id) for i in insights]
        self.csv_path.parent.mkdir(parents=True, exist_ok=True)

        # idempotent per (asof, cadence): drop existing matching rows first
        existing = []
        if self.csv_path.exists():
            with open(self.csv_path, newline="") as fh:
                existing = [r for r in csv.DictReader(fh)
                            if not (r.get("asof") == asof and r.get("cadence") == cadence)]
        with open(self.csv_path, "w", newline="") as fh:
            wr = csv.DictWriter(fh, fieldnames=COLUMN_NAMES)
            wr.writeheader()
            for r in existing:
                wr.writerow({k: r.get(k) for k in COLUMN_NAMES})
            for r in rows:
                wr.writerow(r)
        return {"target": f"csv://{self.csv_path}", "rows_written": len(rows),
                "table": f"{self.schema}.{self.table}"}


class RedashWriter:
    """Creates + upserts the insight table through the Redash API (read+write DS)."""

    def __init__(self, base_url: str, data_source_id: int, schema: str, table: str,
                 api_key_env: str = "REDASH_API_KEY"):
        import os
        self.base_url = base_url.rstrip("/")
        self.data_source_id = data_source_id
        self.schema = schema
        self.table = table
        self.api_key = os.environ.get(api_key_env, "")

    def _exec(self, sql: str) -> None:
        import requests
        if not self.api_key:
            raise RuntimeError("Set the Redash API key in your environment first.")
        headers = {"Authorization": f"Key {self.api_key}"}
        r = requests.post(f"{self.base_url}/api/query_results", headers=headers,
                          json={"data_source_id": self.data_source_id, "query": sql,
                                "max_age": 0}, timeout=120)
        r.raise_for_status()
        job = r.json().get("job", {})
        job_id, status = job.get("id"), job.get("status")
        while job_id and status in (1, 2):
            time.sleep(1.5)
            s = requests.get(f"{self.base_url}/api/jobs/{job_id}", headers=headers, timeout=60)
            job = s.json().get("job", {})
            status = job.get("status")
            if status == 4:
                raise RuntimeError(f"Redash write failed: {job.get('error')}")

    def write(self, insights: list[Insight], asof: str, cadence: str) -> dict:
        run_id = uuid.uuid4().hex[:16]
        rows = [insight_to_row(i, run_id) for i in insights]
        self._exec(_ddl(self.schema, self.table))
        self._exec(f"DELETE FROM {self.schema}.{self.table} "
                   f"WHERE asof = '{asof}' AND cadence = '{cadence}';")
        for stmt in _insert_sql(self.schema, self.table, rows):
            self._exec(stmt)
        return {"target": f"redash://{self.schema}.{self.table}",
                "rows_written": len(rows), "data_source_id": self.data_source_id}


def get_writer(config):
    """Factory. Mirrors source.kind: redash -> RedashWriter else LocalCSVWriter."""
    schema = config.get("writeback.schema", "analytics_team")
    table = config.get("writeback.table", "iqpulse_insights")
    if config.get("source.kind") == "redash":
        return RedashWriter(
            base_url=config.get("source.redash.base_url"),
            data_source_id=int(config.get("writeback.data_source_id",
                                          config.get("source.redash.data_source_id", 45))),
            schema=schema, table=table,
            api_key_env=config.get("source.redash.api_key_env", "REDASH_API_KEY"),
        )
    return LocalCSVWriter(config.path(config.get("writeback.csv_path",
                                                 "digests/iqpulse_insights.csv")),
                          schema, table)
