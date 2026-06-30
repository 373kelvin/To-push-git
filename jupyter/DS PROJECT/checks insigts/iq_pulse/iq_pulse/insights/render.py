"""Render a ranked list of insights into a Markdown digest and JSON."""
from __future__ import annotations

import json
from datetime import datetime

from .model import Insight

_ICON = {"info": "🟢", "warn": "🟡", "critical": "🔴"}
_ARROW = {"up": "▲", "down": "▼", "flat": "■"}


def _fmt_inr(x: float) -> str:
    if x is None or x == 0:
        return "-"
    if abs(x) >= 1e7:
        return f"₹{x/1e7:.2f}Cr"
    if abs(x) >= 1e5:
        return f"₹{x/1e5:.2f}L"
    if abs(x) >= 1e3:
        return f"₹{x/1e3:.1f}K"
    return f"₹{x:.0f}"


def render_markdown(insights: list[Insight], cadence: str, asof: str,
                    top_n: int | None = None) -> str:
    shown = insights[:top_n] if top_n else insights
    lines = [
        f"# IQ Pulse - {cadence.capitalize()} Digest",
        f"_as of {asof} | generated {datetime.now().strftime('%Y-%m-%d %H:%M')} | "
        f"{len(shown)} of {len(insights)} insights_\n",
    ]
    if not shown:
        lines.append("_No material changes detected. All metrics within learned normal bands._")
        return "\n".join(lines)

    # group by area for readability
    by_area: dict[str, list[Insight]] = {}
    for ins in shown:
        by_area.setdefault(ins.area, []).append(ins)

    for area, items in by_area.items():
        lines.append(f"## {area}")
        for ins in items:
            icon = _ICON.get(ins.severity.value, "")
            arr = _ARROW.get(ins.direction, "")
            seg = ""
            if ins.segment:
                seg = " · " + ", ".join(f"{k}={v}" for k, v in ins.segment.items())
            lines.append(f"### {icon} {arr} {ins.title}")
            lines.append(
                f"- **id** `{ins.id}` · **score** {ins.score:.3f} · "
                f"**impact** {_fmt_inr(ins.impact_inr)} · **novelty** {ins.novelty:.2f} · "
                f"**confidence** {ins.confidence:.2f} · **detector** `{ins.detector}`{seg}"
            )
            lines.append(f"- {ins.narrative}")
            if ins.recommended_action:
                lines.append(f"- **Action:** {ins.recommended_action}")
            lines.append("")
    lines.append("---")
    lines.append("_React with `iqpulse feedback <id> up|down` to teach the engine what's useful._")
    return "\n".join(lines)


def render_json(insights: list[Insight]) -> str:
    return json.dumps([ins.to_dict() for ins in insights], indent=2, default=str)
