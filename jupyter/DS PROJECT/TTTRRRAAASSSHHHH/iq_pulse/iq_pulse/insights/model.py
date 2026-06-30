"""The Insight object - the common currency every detector emits."""
from __future__ import annotations

import hashlib
import json
from dataclasses import dataclass, field, asdict
from datetime import datetime, timezone
from enum import Enum
from typing import Any


class Severity(str, Enum):
    INFO = "info"
    WARN = "warn"
    CRITICAL = "critical"

    @property
    def score(self) -> float:
        return {"info": 0.3, "warn": 0.65, "critical": 1.0}[self.value]


@dataclass
class Insight:
    area: str
    detector: str
    metric: str
    title: str
    narrative: str
    direction: str = "flat"                 # up | down | flat
    magnitude: float = 0.0                   # Δ% (fraction) or σ, detector-specific
    value: float | None = None
    baseline: float | None = None
    severity: Severity = Severity.INFO
    impact_inr: float = 0.0
    confidence: float = 0.5
    recommended_action: str = ""
    segment: dict[str, Any] = field(default_factory=dict)
    evidence: dict[str, Any] = field(default_factory=dict)
    cadence: str = "daily"
    asof: str | None = None                  # the date this insight is about (YYYY-MM-DD)

    # filled in downstream
    novelty: float = 1.0
    trust: float = 1.0
    score: float = 0.0
    id: str = ""
    ts_generated: str = field(default_factory=lambda: datetime.now(timezone.utc).isoformat())

    def fingerprint(self) -> str:
        """Stable identity for dedup/novelty: area+metric+segment+direction+detector."""
        seg = json.dumps(self.segment, sort_keys=True)
        raw = f"{self.detector}|{self.area}|{self.metric}|{seg}|{self.direction}"
        return hashlib.sha1(raw.encode()).hexdigest()[:16]

    def finalize_id(self) -> "Insight":
        base = f"{self.fingerprint()}|{self.asof or ''}"
        self.id = hashlib.sha1(base.encode()).hexdigest()[:12]
        return self

    def to_dict(self) -> dict[str, Any]:
        d = asdict(self)
        d["severity"] = self.severity.value
        return d
