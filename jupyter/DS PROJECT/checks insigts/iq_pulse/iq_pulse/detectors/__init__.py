"""Detector ensemble. Each detector emits Insight objects from the panel/events."""
from .base import Detector, DetectorContext
from .anomaly import AnomalyDetector
from .changepoint import ChangepointDetector
from .trend import TrendDetector
from .segment_shift import SegmentShiftDetector
from .crosssell import CrossSellDetector
from .churn import ChurnDetector
from .driver import DriverDetector

ALL_DETECTORS = [
    AnomalyDetector,
    ChangepointDetector,
    TrendDetector,
    SegmentShiftDetector,
    CrossSellDetector,
    ChurnDetector,
    DriverDetector,
]

__all__ = [
    "Detector", "DetectorContext", "ALL_DETECTORS",
    "AnomalyDetector", "ChangepointDetector", "TrendDetector",
    "SegmentShiftDetector", "CrossSellDetector", "ChurnDetector", "DriverDetector",
]
