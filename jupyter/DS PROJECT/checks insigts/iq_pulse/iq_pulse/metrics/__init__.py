"""Metric layer: KPI catalog + daily panel builder."""
from .builder import build_panel, PanelResult
from .catalog import METRIC_CATALOG, AREAS

__all__ = ["build_panel", "PanelResult", "METRIC_CATALOG", "AREAS"]
