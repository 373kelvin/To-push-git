"""Pluggable data sources. All return a validated events DataFrame (the contract)."""
from __future__ import annotations

import os
from pathlib import Path

import pandas as pd

from .schema import validate_events
from .synth import generate_events


def _load_env_files() -> None:
    """Load REDASH_* / REDSHIFT_* vars from standard local env files."""
    paths = (
        Path(__file__).resolve().parent.parent.parent / ".env",
        Path.home() / ".cursor" / "db.env",
        Path.home() / ".cursor" / "redash.env",
    )
    for path in paths:
        if not path.is_file():
            continue
        with open(path, encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                if line.startswith("export "):
                    line = line[len("export ") :]
                key, _, value = line.partition("=")
                key = key.strip()
                value = value.strip().strip('"').strip("'")
                if key and key not in os.environ:
                    os.environ[key] = value


def _events_sql(table: str, lookback_days: int) -> str:
    cols = (
        "client_id, traded_date, main_product, sub_product, etf_flag, platform, "
        "txn_type, original_order_type, investment_idea_flag, orders, brokerage, turnover"
    )
    return (
        f"SELECT {cols} FROM {table} "
        f"WHERE traded_date >= CURRENT_DATE - {int(lookback_days)}"
    )


class BaseSource:
    def load_events(self) -> pd.DataFrame:  # pragma: no cover - interface
        raise NotImplementedError


class SyntheticSource(BaseSource):
    """Generates a realistic panel that mirrors the real table. Zero credentials."""

    def __init__(self, days: int = 200, users: int = 6000, seed: int = 7,
                 cache_path: str | os.PathLike | None = None):
        self.days = days
        self.users = users
        self.seed = seed
        self.cache_path = Path(cache_path) if cache_path else None

    def load_events(self) -> pd.DataFrame:
        if self.cache_path and self.cache_path.exists():
            return validate_events(pd.read_csv(self.cache_path))
        df = generate_events(self.days, self.users, self.seed)
        if self.cache_path:
            self.cache_path.parent.mkdir(parents=True, exist_ok=True)
            df.to_csv(self.cache_path, index=False)
        return validate_events(df)


class CSVSource(BaseSource):
    """Reads a local extract that already matches the contract."""

    def __init__(self, path: str | os.PathLike):
        self.path = Path(path)

    def load_events(self) -> pd.DataFrame:
        return validate_events(pd.read_csv(self.path))


class RedashSource(BaseSource):
    """Reads from Redash via its REST API.

    Read-only: it runs an ad-hoc results fetch against a *new* scratch query.
    It never edits existing saved queries. Requires `requests` + an API key in env.
    """

    def __init__(self, base_url: str, data_source_id: int, table: str,
                 api_key_env: str = "REDASH_API_KEY", lookback_days: int = 180):
        _load_env_files()
        self.base_url = base_url.rstrip("/")
        self.data_source_id = data_source_id
        self.table = table
        self.api_key = os.environ.get(api_key_env, "")
        self.lookback_days = lookback_days

    def _sql(self) -> str:
        return _events_sql(self.table, self.lookback_days)

    def load_events(self) -> pd.DataFrame:
        try:
            import requests  # noqa: F401  (only needed in redash mode)
        except ImportError as e:  # pragma: no cover
            raise RuntimeError("RedashSource needs `pip install requests`.") from e
        import time

        import requests
        if not self.api_key:
            raise RuntimeError(
                "Set REDASH_API_KEY in your environment (~/.cursor/redash.env)."
            )
        headers = {"Authorization": f"Key {self.api_key}"}
        # submit ad-hoc job
        r = requests.post(f"{self.base_url}/api/query_results", headers=headers, json={
            "data_source_id": self.data_source_id, "query": self._sql(), "max_age": 0,
        }, timeout=60)
        r.raise_for_status()
        job = r.json().get("job", {})
        job_id = job.get("id")
        result_id = job.get("query_result_id")
        while job_id and not result_id:
            time.sleep(2)
            s = requests.get(f"{self.base_url}/api/jobs/{job_id}", headers=headers, timeout=60)
            j = s.json().get("job", {})
            if j.get("status") == 3:
                result_id = j.get("query_result_id")
            elif j.get("status") == 4:
                raise RuntimeError(f"Redash job failed: {j.get('error')}")
        res = requests.get(f"{self.base_url}/api/query_results/{result_id}.json",
                           headers=headers, timeout=120)
        rows = res.json()["query_result"]["data"]["rows"]
        return validate_events(pd.DataFrame(rows))


class RedshiftSource(BaseSource):
    """Reads directly from Redshift via SQLAlchemy (preferred for large extracts).

    Set REDSHIFT_URI in ~/.cursor/db.env or the project .env file.
    Optional local parquet cache avoids re-downloading on every run.
    """

    def __init__(
        self,
        table: str,
        lookback_days: int = 90,
        uri_env: str = "REDSHIFT_URI",
        cache_path: str | os.PathLike | None = None,
        cache_ttl_hours: int = 12,
        chunksize: int = 100_000,
    ):
        _load_env_files()
        self.table = table
        self.lookback_days = lookback_days
        self.uri = os.environ.get(uri_env, "").strip()
        self.cache_path = Path(cache_path) if cache_path else None
        self.cache_ttl_hours = cache_ttl_hours
        self.chunksize = chunksize

    def _sql(self) -> str:
        return _events_sql(self.table, self.lookback_days)

    def _cache_fresh(self) -> bool:
        if not self.cache_path or not self.cache_path.exists():
            return False
        if self.cache_ttl_hours <= 0:
            return False
        age_h = (pd.Timestamp.now().timestamp() - self.cache_path.stat().st_mtime) / 3600
        return age_h < self.cache_ttl_hours

    def load_events(self) -> pd.DataFrame:
        if self._cache_fresh():
            print(f"[redshift] using cached extract -> {self.cache_path}")
            return validate_events(pd.read_parquet(self.cache_path))

        if not self.uri:
            raise RuntimeError(
                "Set REDSHIFT_URI in ~/.cursor/db.env (see db.env.example)."
            )

        try:
            from sqlalchemy import create_engine, text
        except ImportError as e:  # pragma: no cover
            raise RuntimeError("RedshiftSource needs `pip install sqlalchemy`.") from e

        sql = self._sql()
        print(f"[redshift] fetching {self.lookback_days}d from {self.table} ...")
        engine = create_engine(self.uri)
        with engine.connect() as conn:
            if self.chunksize:
                parts = pd.read_sql(text(sql), conn, chunksize=self.chunksize)
                df = pd.concat(parts, ignore_index=True)
            else:
                df = pd.read_sql(text(sql), conn)

        print(f"[redshift] fetched {len(df):,} rows")
        df = validate_events(df)
        if self.cache_path:
            self.cache_path.parent.mkdir(parents=True, exist_ok=True)
            df.to_parquet(self.cache_path, index=False)
            print(f"[redshift] cached -> {self.cache_path}")
        return df


def get_source(config) -> BaseSource:
    """Factory: build the configured source from a Config object."""
    kind = config.get("source.kind", "synthetic")
    if kind == "synthetic":
        return SyntheticSource(cache_path=config.path("data/events.csv"))
    if kind == "csv":
        return CSVSource(config.path(config.get("source.csv_path", "data/events.csv")))
    if kind == "redash":
        return RedashSource(
            base_url=config.get("source.redash.base_url"),
            data_source_id=int(config.get("source.redash.data_source_id", 45)),
            table=config.get("source.redash.table"),
            api_key_env=config.get("source.redash.api_key_env", "REDASH_API_KEY"),
            lookback_days=int(config.get("source.redash.lookback_days", 180)),
        )
    if kind == "redshift":
        cache = config.get("source.redshift.cache_path")
        return RedshiftSource(
            table=config.get(
                "source.redshift.table",
                config.get("source.redash.table",
                            "analytics_team.pml_product_orders_brokerage_table_v2"),
            ),
            lookback_days=int(config.get("source.redshift.lookback_days", 90)),
            uri_env=config.get("source.redshift.uri_env", "REDSHIFT_URI"),
            cache_path=config.path(cache) if cache else None,
            cache_ttl_hours=int(config.get("source.redshift.cache_ttl_hours", 12)),
            chunksize=int(config.get("source.redshift.chunksize", 100_000)),
        )
    raise ValueError(f"unknown source.kind: {kind}")
