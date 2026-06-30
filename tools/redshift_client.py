"""Redshift connection — reads credentials from env file (never commit secrets)."""

from __future__ import annotations

import os
from contextlib import contextmanager
from pathlib import Path

import pandas as pd
import redshift_connector
from dotenv import load_dotenv

from paths import HUB, TOOLS

ENV_CANDIDATES = [
    TOOLS / "redshift.env",
    Path.home() / ".cursor" / "redshift.env",
    HUB.parent / "query making " / "analysis redshift" / ".env",
]

def _load_env() -> None:
    for p in ENV_CANDIDATES:
        if p.is_file():
            load_dotenv(p, override=False)
    if not os.environ.get("REDSHIFT_HOST"):
        raise RuntimeError(
            "Redshift credentials missing. Copy redshift.env.example or use "
            "'query making /analysis redshift/.env'"
        )


_load_env()


def get_connection_params() -> dict[str, str | int]:
    host = os.environ["REDSHIFT_HOST"]
    database = os.environ["REDSHIFT_DB"]
    user = os.environ["REDSHIFT_USER"]
    password = os.environ["REDSHIFT_PWD"]
    port = int(os.environ.get("REDSHIFT_PORT", "5439"))
    return {"host": host, "port": port, "database": database, "user": user, "password": password}


@contextmanager
def redshift_connection():
    conn = redshift_connector.connect(**get_connection_params())
    try:
        yield conn
    finally:
        conn.close()


def run_query(sql: str) -> pd.DataFrame:
    with redshift_connection() as conn:
        return pd.read_sql(sql, conn)
