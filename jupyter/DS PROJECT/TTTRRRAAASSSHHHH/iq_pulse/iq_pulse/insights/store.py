"""Persistent state: insights, novelty/dedup memory, feedback, detector trust.

Backed by SQLite (stdlib). This is the engine's memory - it is what lets the
system avoid repeating itself and learn which detectors are worth listening to.
"""
from __future__ import annotations

import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path

from .model import Insight

_SCHEMA = """
CREATE TABLE IF NOT EXISTS insights (
    id TEXT, fingerprint TEXT, asof TEXT, ts_generated TEXT,
    area TEXT, detector TEXT, metric TEXT, segment_json TEXT,
    direction TEXT, magnitude REAL, value REAL, baseline REAL,
    severity TEXT, impact_inr REAL, confidence REAL,
    novelty REAL, trust REAL, score REAL,
    title TEXT, narrative TEXT, action TEXT, evidence_json TEXT, cadence TEXT
);
CREATE INDEX IF NOT EXISTS ix_fp ON insights(fingerprint);
CREATE INDEX IF NOT EXISTS ix_id ON insights(id);

CREATE TABLE IF NOT EXISTS feedback (
    insight_id TEXT, fingerprint TEXT, detector TEXT, vote INTEGER, ts TEXT
);

CREATE TABLE IF NOT EXISTS detector_stats (
    detector TEXT PRIMARY KEY, up INTEGER DEFAULT 0, down INTEGER DEFAULT 0
);

CREATE TABLE IF NOT EXISTS baselines (
    metric TEXT, segment TEXT, payload TEXT, updated_at TEXT,
    PRIMARY KEY (metric, segment)
);
"""


class InsightStore:
    def __init__(self, path: str | Path, suppress_window_days: int = 7):
        self.path = str(path)
        Path(self.path).parent.mkdir(parents=True, exist_ok=True)
        self.suppress_window = suppress_window_days
        self.conn = sqlite3.connect(self.path)
        self.conn.row_factory = sqlite3.Row
        self.conn.executescript(_SCHEMA)
        self.conn.commit()

    # ---------- novelty / memory ----------
    def compute_novelty(self, ins: Insight) -> float:
        """1.0 = never seen; decays toward 0.15 if reported recently, re-escalates if worse."""
        cur = self.conn.execute(
            "SELECT asof, magnitude FROM insights WHERE fingerprint=? ORDER BY asof DESC LIMIT 1",
            (ins.fingerprint(),),
        )
        row = cur.fetchone()
        if row is None or not row["asof"]:
            return 1.0
        try:
            prev = datetime.fromisoformat(row["asof"]).date()
            now = datetime.fromisoformat(ins.asof).date() if ins.asof else datetime.now().date()
            days = max((now - prev).days, 0)
        except Exception:
            days = self.suppress_window
        novelty = min(1.0, max(0.15, days / float(self.suppress_window)))
        prev_mag = abs(row["magnitude"] or 0.0)
        if prev_mag > 0 and abs(ins.magnitude) > 1.5 * prev_mag:
            novelty = max(novelty, 0.7)  # worsening -> worth resurfacing
        return round(novelty, 3)

    # ---------- detector trust ----------
    def detector_trust(self, detector: str) -> float:
        cur = self.conn.execute(
            "SELECT up, down FROM detector_stats WHERE detector=?", (detector,))
        row = cur.fetchone()
        up = row["up"] if row else 0
        down = row["down"] if row else 0
        return round((up + 1) / (up + down + 2), 3)  # Beta(1,1) posterior mean

    def record_feedback(self, insight_id: str, vote: int) -> str:
        cur = self.conn.execute("SELECT fingerprint, detector FROM insights WHERE id=? LIMIT 1",
                                (insight_id,))
        row = cur.fetchone()
        if row is None:
            return f"no insight with id {insight_id}"
        detector = row["detector"]
        self.conn.execute(
            "INSERT INTO feedback(insight_id, fingerprint, detector, vote, ts) VALUES (?,?,?,?,?)",
            (insight_id, row["fingerprint"], detector, 1 if vote > 0 else -1,
             datetime.now(timezone.utc).isoformat()),
        )
        self.conn.execute(
            "INSERT INTO detector_stats(detector, up, down) VALUES (?,?,?) "
            "ON CONFLICT(detector) DO UPDATE SET up=up+?, down=down+?",
            (detector, 1 if vote > 0 else 0, 1 if vote < 0 else 0,
             1 if vote > 0 else 0, 1 if vote < 0 else 0),
        )
        self.conn.commit()
        return f"recorded {'👍' if vote > 0 else '👎'} for {insight_id} (detector={detector})"

    # ---------- persistence ----------
    def save_insights(self, insights: list[Insight]) -> None:
        for ins in insights:
            self.conn.execute(
                "INSERT INTO insights VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (ins.id, ins.fingerprint(), ins.asof, ins.ts_generated, ins.area,
                 ins.detector, ins.metric, json.dumps(ins.segment), ins.direction,
                 float(ins.magnitude), _f(ins.value), _f(ins.baseline),
                 ins.severity.value, float(ins.impact_inr), float(ins.confidence),
                 float(ins.novelty), float(ins.trust), float(ins.score),
                 ins.title, ins.narrative, ins.recommended_action,
                 json.dumps(ins.evidence), ins.cadence),
            )
        self.conn.commit()

    # ---------- baselines passthrough (used by learning.baselines) ----------
    def save_baseline(self, metric: str, segment: str, payload: dict) -> None:
        self.conn.execute(
            "INSERT INTO baselines(metric, segment, payload, updated_at) VALUES (?,?,?,?) "
            "ON CONFLICT(metric, segment) DO UPDATE SET payload=?, updated_at=?",
            (metric, segment, json.dumps(payload), datetime.now(timezone.utc).isoformat(),
             json.dumps(payload), datetime.now(timezone.utc).isoformat()),
        )
        self.conn.commit()

    def load_baseline(self, metric: str, segment: str) -> dict | None:
        cur = self.conn.execute(
            "SELECT payload FROM baselines WHERE metric=? AND segment=?", (metric, segment))
        row = cur.fetchone()
        return json.loads(row["payload"]) if row else None

    def close(self) -> None:
        self.conn.close()


def _f(x):
    return None if x is None else float(x)
