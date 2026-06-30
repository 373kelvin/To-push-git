"""Detector interface + shared context object passed to every detector."""
from __future__ import annotations

from dataclasses import dataclass
from typing import Any

import pandas as pd

from ..insights.model import Insight
from ..metrics.builder import PanelResult


@dataclass
class DetectorContext:
    panel: PanelResult
    events: pd.DataFrame
    config: Any
    asof: pd.Timestamp
    cadence: str = "daily"
    window_days: int = 1     # how many trailing days this run is "about"

    def cfg(self, dotted: str, default: Any = None) -> Any:
        return self.config.get(dotted, default)


class Detector:
    """Base detector. Subclasses set `name` and implement `detect`."""

    name: str = "detector"
    enabled_key: str | None = None   # config flag, e.g. 'detectors.anomaly.enabled'

    def is_enabled(self, ctx: DetectorContext) -> bool:
        if self.enabled_key is None:
            return True
        return bool(ctx.cfg(self.enabled_key, True))

    def detect(self, ctx: DetectorContext) -> list[Insight]:  # pragma: no cover - interface
        raise NotImplementedError
