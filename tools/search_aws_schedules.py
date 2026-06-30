#!/usr/bin/env python3
"""
Search ONLY the "Scheduled queries (193+)" box on cluster Schedules tab.

NOT Resize schedules / Pause and resume — those are separate panels.

Usage:
  python3 search_aws_schedules.py LK1
  python3 search_aws_schedules.py LK1 --sql
"""

from __future__ import annotations

import json
import re
import sys
from datetime import datetime
from pathlib import Path

from aws_chrome_session import load_aws_cookies
from aws_console_urls import SCHEDULES_LIST_URL
from paths import AWS

OUT_DIR = AWS / "search_results"
CONSOLE = "https://ap-south-1.console.aws.amazon.com"


def info(msg: str) -> None:
    print(f"  → {msg}", flush=True)


def scheduled_queries_panel(page):
    """The panel headed 'Scheduled queries (193+)' — not Resize / Pause-resume."""
    return page.locator(
        "xpath=//*[contains(normalize-space(.), 'Scheduled queries') "
        "and contains(., '+') "
        "and not(contains(., 'Resize schedules')) "
        "and not(contains(., 'Pause and resume'))]"
    ).first


def scheduled_queries_search_input(page):
    panel = scheduled_queries_panel(page)
    panel.wait_for(state="visible", timeout=45_000)
    inp = panel.locator(
        "input[placeholder*='Search' i], input[type='search'], input.awsui-input, input"
    ).first
    return inp, panel


def scrape_scheduled_query_names(page) -> list[str]:
    """Names from Scheduled queries table only."""
    panel = scheduled_queries_panel(page)
    return panel.evaluate(
        """
        (panel) => {
          const names = new Set();
          const re = /(QS-analytic-[a-f0-9]+-[A-Za-z0-9_.-]+|QS-analytics-prod-bi-[A-Za-z0-9_.-]+)/g;
          const text = panel.innerText || '';
          let m;
          while ((m = re.exec(text))) names.add(m[1]);
          panel.querySelectorAll('table tbody tr, [role="row"]').forEach(row => {
            const t = row.innerText || '';
            while ((m = re.exec(t))) names.add(m[1]);
          });
          panel.querySelectorAll('a').forEach(a => {
            const t = (a.innerText || '').trim();
            if (/^QS[-_]/.test(t)) names.add(t);
          });
          return Array.from(names).sort();
        }
        """,
        panel,
    )


def match_count_text(page) -> str:
    panel = scheduled_queries_panel(page)
    t = panel.inner_text(timeout=5000)
    m = re.search(r"(\d+)\s+match", t, re.I)
    return m.group(0) if m else "?"


def extract_sql_js() -> str:
    return """
    async () => {
      const m = document.querySelector('.monaco-editor');
      if (!m) return '';
      const lines = m.querySelectorAll('.view-line');
      return Array.from(lines).map(x => x.textContent || '').join('\\n');
    }
    """


def run_search(term: str, with_sql: bool) -> dict:
    from playwright.sync_api import sync_playwright

    cookies = load_aws_cookies()
    if len(cookies) < 3:
        sys.exit("Log into AWS in Chrome → cluster Schedules tab → then retry.")

    results: list[dict] = []

    with sync_playwright() as p:
        browser = p.chromium.launch(channel="chrome", headless=False)
        ctx = browser.new_context(viewport={"width": 1600, "height": 1000})
        page = ctx.new_page()
        page.goto(CONSOLE, wait_until="domcontentloaded", timeout=60_000)
        ctx.add_cookies(cookies)

        print(f"\n=== Scheduled queries search: {term!r} ===")
        info("NOT typing in Resize schedules — only Scheduled queries (193+)")
        page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=120_000)

        inp, panel = scheduled_queries_search_input(page)
        info("Waiting for Scheduled queries rows to load …")
        for i in range(25):
            page.wait_for_timeout(800)
            n = len(scrape_scheduled_query_names(page))
            info(f"  … {n} names in Scheduled queries panel")
            if n >= 3:
                break
            page.evaluate("window.scrollTo(0, document.body.scrollHeight)")

        inp.click(timeout=8000)
        inp.fill("")
        inp.press_sequentially(term, delay=30)
        page.wait_for_timeout(2500)

        matches = match_count_text(page)
        names = scrape_scheduled_query_names(page)
        info(f"UI shows: {matches}")
        info(f"Scraped {len(names)} schedule name(s)")

        for i, name in enumerate(names, 1):
            entry = {"name": name, "index": i}
            print(f"  {i:2}. {name}")
            if with_sql:
                try:
                    row = panel.locator(f"text={name}").first
                    row.click(timeout=8000)
                    page.wait_for_timeout(2000)
                    page.wait_for_selector("text=Query statement", timeout=15_000)
                    sql = page.evaluate(extract_sql_js())
                    entry["sql"] = sql
                    entry["sql_len"] = len(sql or "")
                    info(f"      sql chars: {entry['sql_len']}")
                    page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=60_000)
                    inp, panel = scheduled_queries_search_input(page)
                    inp.fill(term)
                    page.wait_for_timeout(1500)
                except Exception as exc:
                    entry["error"] = str(exc)
            results.append(entry)

        OUT_DIR.mkdir(parents=True, exist_ok=True)
        browser.close()

    return {
        "search_term": term,
        "ui_match_text": matches,
        "searched_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "count": len(names),
        "names": names,
        "results": results,
        "note": "Search box = Scheduled queries (193+) panel only",
    }


def main() -> int:
    term = "LK1"
    with_sql = "--sql" in sys.argv or "-s" in sys.argv
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    if args:
        term = args[0]

    data = run_search(term, with_sql)
    slug = re.sub(r"[^\w]+", "-", term.strip()).strip("-").lower()
    path = OUT_DIR / f"{slug}-scheduled-queries.json"
    txt = OUT_DIR / f"{slug}-scheduled-queries.txt"
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False), encoding="utf-8")
    txt.write_text(
        "\n".join(
            [
                f"# Scheduled queries (193+) search: {term!r}",
                f"# UI: {data.get('ui_match_text')}",
                f"# Found: {data['count']}",
                "",
                *data["names"],
                "",
            ]
        ),
        encoding="utf-8",
    )
    print(f"\nSaved:\n  {txt}\n  {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
