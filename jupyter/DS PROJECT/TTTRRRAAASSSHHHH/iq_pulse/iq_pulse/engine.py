"""The orchestrator: source -> panel -> detectors -> rank -> store -> render."""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import pandas as pd

from .config import Config
from .data import get_source
from .detectors import ALL_DETECTORS
from .detectors.base import DetectorContext
from .insights import InsightStore, rank_insights, render_markdown, render_json
from .insights.model import Insight
from .metrics import build_panel

# which detectors run at each cadence
CADENCE_DETECTORS = {
    "daily": {"anomaly", "segment_shift", "churn"},
    "weekly": {"anomaly", "segment_shift", "changepoint", "trend", "crosssell", "churn", "driver"},
    "monthly": {"anomaly", "segment_shift", "changepoint", "trend", "crosssell",
                "churn", "driver"},
    "adhoc": {"anomaly", "segment_shift", "changepoint", "trend", "crosssell",
              "churn", "driver"},
}


@dataclass
class RunResult:
    cadence: str
    asof: pd.Timestamp
    insights: list[Insight]
    markdown: str
    json: str


class Engine:
    def __init__(self, config: Config):
        self.config = config
        self.store = InsightStore(config.path(config.get("store.path", "iqpulse_state.db")))

    def load_panel(self, events: "pd.DataFrame | None" = None):
        if events is None:
            events = get_source(self.config).load_events()
        else:
            from .data.schema import validate_events
            events = validate_events(events)
        dims = self.config.get("metrics.segment_dimensions", ["sub_product", "platform"])
        panel = build_panel(events, dims)
        return events, panel

    def run(self, cadence: str = "daily", asof: str | None = None,
            area: str | None = None, window_days: int | None = None,
            persist: bool = True, write_files: bool = True,
            write_back: bool | None = None,
            events: "pd.DataFrame | None" = None) -> RunResult:
        events, panel = self.load_panel(events)
        asof_ts = pd.Timestamp(asof).normalize() if asof else panel.dates.max()

        want = CADENCE_DETECTORS.get(cadence, CADENCE_DETECTORS["daily"])
        ctx = DetectorContext(panel=panel, events=events, config=self.config,
                              asof=asof_ts, cadence=cadence,
                              window_days=window_days or self._default_window(cadence))

        raw: list[Insight] = []
        for det_cls in ALL_DETECTORS:
            det = det_cls()
            if det.name not in want or not det.is_enabled(ctx):
                continue
            try:
                raw.extend(det.detect(ctx))
            except Exception as e:  # one bad detector never kills the run
                print(f"[warn] detector {det.name} failed: {e}")

        if area:
            raw = [i for i in raw if i.area.lower() == area.lower()]

        weights = self.config.get("ranking.weights", {})
        ranked = rank_insights(raw, self.store, weights)
        top_n = self.config.get(f"ranking.{cadence}_top_n",
                               self.config.get("ranking.daily_top_n", 8))

        if persist:
            self.store.save_insights(ranked)

        md = render_markdown(ranked, cadence, str(asof_ts.date()), top_n=top_n)
        js = render_json(ranked[:top_n] if top_n else ranked)

        if write_files:
            out_dir = self.config.path("digests")
            out_dir.mkdir(parents=True, exist_ok=True)
            stamp = f"{cadence}_{asof_ts.date()}"
            (out_dir / f"{stamp}.md").write_text(md)
            (out_dir / f"{stamp}.json").write_text(js)

        do_wb = self.config.get("writeback.enabled", False) if write_back is None else write_back
        if do_wb:
            self._write_back(ranked, str(asof_ts.date()), cadence)

        return RunResult(cadence=cadence, asof=asof_ts, insights=ranked, markdown=md, json=js)

    def _write_back(self, insights: list[Insight], asof: str, cadence: str) -> None:
        """Push insights to the warehouse table (or local CSV mirror) + emit SQL."""
        from .writeback import get_writer, build_sql_script, insight_to_row

        # always emit a paste-ready .sql script (useful when API writes are blocked)
        if self.config.get("writeback.emit_sql", True):
            schema = self.config.get("writeback.schema", "analytics_team")
            table = self.config.get("writeback.table", "iqpulse_insights")
            rows = [insight_to_row(i, "sql_export") for i in insights]
            sql = build_sql_script(schema, table, rows, asof, cadence)
            out_dir = self.config.path("digests")
            out_dir.mkdir(parents=True, exist_ok=True)
            (out_dir / f"writeback_{cadence}_{asof}.sql").write_text(sql)

        try:
            info = get_writer(self.config).write(insights, asof, cadence)
            print(f"[writeback] {info['rows_written']} rows -> {info['target']}")
        except Exception as e:
            print(f"[writeback] skipped live write ({e}); SQL script still emitted.")

    @staticmethod
    def _default_window(cadence: str) -> int:
        return {"daily": 1, "weekly": 7, "monthly": 30, "adhoc": 14}.get(cadence, 1)

    def feedback(self, insight_id: str, vote: str) -> str:
        return self.store.record_feedback(insight_id, 1 if vote.lower() in ("up", "+", "good") else -1)

    def close(self):
        self.store.close()
