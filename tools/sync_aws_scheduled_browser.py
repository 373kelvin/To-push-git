#!/usr/bin/env python3
"""
Capture AWS Scheduled Queries from the classic Query Editor (NOT v2).

Visible workflow — you always see what step we are on in Terminal.

Modes:
  python3 sync_aws_scheduled_browser.py --guide
      Opens YOUR Chrome, you SSO + wait for list, save page, we parse it.

  python3 sync_aws_scheduled_browser.py --html path/to/page.html
      Parse a page you saved from Chrome (File → Save Page As).

  python3 sync_aws_scheduled_browser.py --wait
      Opens a separate automation Chrome window; press Enter when list is full.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path
from urllib.parse import unquote

from aws_console_urls import AWS_REGION, NAV_STEPS_SHORT, schedule_detail_url, schedule_list_url
from browser_utils import chrome_open_or_same_tab
from paths import AWS, AWS_CATALOG

TOOLS_DIR = Path(__file__).resolve().parent
PROFILE_DIR = TOOLS_DIR / ".aws-browser-profile"
DEFAULT_SAVE = TOOLS_DIR / "aws_scheduled_page.html"
LINKS_PATH = AWS / "console_links.txt"
LIST_URL = schedule_list_url(AWS_REGION)
WAIT_SEC = 90
STABLE_ROUNDS = 3


def step(msg: str) -> None:
    print(f"\n{'=' * 60}", flush=True)
    print(msg, flush=True)
    print("=" * 60, flush=True)


def info(msg: str) -> None:
    print(f"  → {msg}", flush=True)


def console_url(name: str) -> str:
    return schedule_detail_url(name, AWS_REGION)


def slugify(name: str, max_len: int = 80) -> str:
    slug = re.sub(r"[^\w\s.-]", "", name.lower())
    slug = re.sub(r"[\s_]+", "-", slug).strip("-")
    return (slug[:max_len] or "job").rstrip("-")


def extract_schedules_from_html(html: str) -> set[str]:
    names: set[str] = set()
    for m in re.finditer(
        r"(?:schedule=|scheduledQueryName=)([A-Za-z0-9_%.-]+)",
        html,
    ):
        names.add(unquote(m.group(1)).replace("+", " "))
    for m in re.finditer(
        r"(QS-analytic-[a-f0-9]+-[A-Za-z0-9_.-]+|QS-analytics-prod-bi-[A-Za-z0-9_.-]+|analytics-prod-bi-schedule-query-\d+)",
        html,
    ):
        names.add(m.group(1))
    return names


def open_user_chrome() -> None:
    step("STEP 1 — Opening cluster Schedules tab in YOUR Chrome")
    info(LIST_URL)
    info(f"Cluster: analytics-prod-bi")
    info('Look for: "Scheduled queries (193+)" — wait for placeholder to finish loading')
    info("Opening in SAME Chrome tab (not a new tab)")
    chrome_open_or_same_tab(LIST_URL)


def scrape_from_html_file(path: Path) -> set[str]:
    step(f"STEP — Reading saved page: {path.name}")
    if not path.exists():
        info(f"File not found: {path}")
        info("In Chrome: File → Save Page As → Webpage, Complete")
        info(f"Save to: {DEFAULT_SAVE}")
        return set()
    html = path.read_text(encoding="utf-8", errors="replace")
    info(f"Read {len(html):,} bytes of HTML")
    names = extract_schedules_from_html(html)
    info(f"Found {len(names)} schedule names")
    if names:
        for i, n in enumerate(sorted(names)[:5]):
            info(f"  sample {i + 1}: {n}")
        if len(names) > 5:
            info(f"  … and {len(names) - 5} more")
    return names


def scrape_with_playwright(manual_wait: bool) -> set[str]:
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        step("ERROR — Playwright not installed")
        info("Run: pip3 install playwright && python3 -m playwright install chrome")
        sys.exit(1)

    PROFILE_DIR.mkdir(parents=True, exist_ok=True)
    names: set[str] = set()

    step("STEP — Opening AUTOMATION Chrome (separate window — NOT your normal Chrome)")
    info(f"Profile folder: {PROFILE_DIR}")
    info(NAV_STEPS_SHORT)
    info(LIST_URL)

    with sync_playwright() as p:
        context = p.chromium.launch_persistent_context(
            str(PROFILE_DIR),
            channel="chrome",
            headless=False,
            viewport={"width": 1400, "height": 900},
        )
        page = context.pages[0] if context.pages else context.new_page()
        info("Navigating …")
        page.goto(LIST_URL, wait_until="domcontentloaded", timeout=120_000)
        info("Watch the Chrome window — click Scheduled queries if needed")

        if manual_wait:
            print(
                "\n>>> When EVERY schedule is visible, press ENTER here … ",
                flush=True,
            )
            input()
            html = page.content()
            names = extract_schedules_from_html(html)
            info(f"Captured {len(names)} schedule names")
        else:
            step(f"Auto-scroll — waiting up to {WAIT_SEC}s")
            stable = 0
            prev = 0
            deadline = time.time() + WAIT_SEC
            tick = 0
            while time.time() < deadline:
                page.evaluate("window.scrollTo(0, document.body.scrollHeight)")
                page.wait_for_timeout(1500)
                html = page.content()
                names = extract_schedules_from_html(html)
                n = len(names)
                tick += 1
                info(f"[{tick}] scrolling … found {n} schedules so far")
                if n > 0 and n == prev:
                    stable += 1
                    if stable >= STABLE_ROUNDS:
                        info("Count stable — assuming list is complete")
                        break
                else:
                    stable = 0
                prev = n

        context.close()

    return names


def save_catalog(names: set[str]) -> None:
    synced = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    jobs = []
    for name in sorted(names):
        jobs.append(
            {
                "id": slugify(name),
                "name": name,
                "status": "unknown",
                "console_url": console_url(name),
                "source": "aws_console_browser",
            }
        )

    catalog = {
        "synced_at": synced,
        "source": "aws_console_browser_scrape",
        "aws_region": AWS_REGION,
        "console_nav": NAV_STEPS_SHORT,
        "total": len(jobs),
        "note": "Cluster analytics-prod-bi → Schedules tab. SQL still in console per job.",
        "jobs": jobs,
    }
    AWS.mkdir(parents=True, exist_ok=True)
    AWS_CATALOG.write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")

    lines = [
        "# AWS scheduled queries — classic Query Editor (NOT v2)",
        f"# synced: {synced}",
        f"# nav: {NAV_STEPS_SHORT}",
        "",
    ]
    for j in jobs:
        lines.append(j["name"])
        lines.append(f"  {j['console_url']}")
        lines.append("")
    LINKS_PATH.write_text("\n".join(lines), encoding="utf-8")

    step(f"DONE — Saved {len(jobs)} schedules")
    info(f"catalog: {AWS_CATALOG}")
    info(f"links:   {LINKS_PATH}")


def run_guide() -> int:
    open_user_chrome()
    step("STEP 2 — YOU: wait on the Schedules tab")
    info('Section "Scheduled queries (193+)" — wait until every query row appears')
    info("Scroll down if needed.")
    step("STEP 3 — YOU: save the page")
    info("Chrome: File → Save Page As → Webpage, Complete")
    info(f"Save as: {DEFAULT_SAVE}")
    print("\n>>> When saved, press ENTER here … ", flush=True)
    input()
    names = scrape_from_html_file(DEFAULT_SAVE)
    if not names:
        step("Nothing captured yet")
        info("Check the save path and try again.")
        return 1
    save_catalog(names)
    return 0


def main() -> int:
    args = sys.argv[1:]

    if "--guide" in args or "-g" in args:
        return run_guide()

    html_path = None
    for i, a in enumerate(args):
        if a in ("--html", "-f") and i + 1 < len(args):
            html_path = Path(args[i + 1]).expanduser()
            break

    if html_path:
        names = scrape_from_html_file(html_path)
    else:
        manual = "--wait" in args or "-w" in args
        names = scrape_with_playwright(manual_wait=manual)

    if not names:
        step("No schedules found")
        info("Recommended: python3 sync_aws_scheduled_browser.py --guide")
        return 1

    save_catalog(names)
    info("Refresh dashboard AWS tab to see links.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
