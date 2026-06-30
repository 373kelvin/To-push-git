#!/usr/bin/env python3
"""Diagnose clipboard stale issue — compares pbpaste vs browser vs Monaco for 2 jobs."""

from __future__ import annotations

import hashlib
import json
import sys

from aws_console_urls import schedule_detail_url
from clipboard_utils import clip_hash, read_clipboard, read_system_clipboard
from paths import AWS
from sync_aws_scheduled_sql import (
    connect_page,
    copy_sql_to_clipboard,
    editor_fingerprint,
    extract_sql_js,
    wait_for_schedule_ready,
)


def main() -> int:
    jobs = json.loads((AWS / "schedule_list.json").read_text()).get("jobs") or []
    jobs = jobs[:2]
    if len(jobs) < 2:
        sys.exit("Need schedule_list.json with 2+ jobs")

    from playwright.sync_api import sync_playwright

    with sync_playwright() as p:
        page, browser, _ = connect_page(p, prefer_cdp=False)
        prev_sql = ""
        prev_fp = ""

        for i, job in enumerate(jobs, 1):
            name = job["name"]
            url = schedule_detail_url(name)
            print(f"\n{'='*60}\nJOB {i}: {name}\n{'='*60}")
            page.goto(url, wait_until="domcontentloaded", timeout=90_000)
            fp = wait_for_schedule_ready(page, name, old_editor_fp=prev_fp)
            monaco = page.evaluate(extract_sql_js()) or ""
            print(f"  editor fp changed: {prev_fp[:40]!r} → {fp[:40]!r}")
            print(f"  monaco chars: {len(monaco)}")

            copy_sql_to_clipboard(page)
            page.wait_for_timeout(800)
            sys_clip = read_system_clipboard()
            all_clip = read_clipboard(page)
            print(f"  pbpaste chars: {len(sys_clip)}  hash: {clip_hash(sys_clip)}")
            print(f"  read_clipboard chars: {len(all_clip)}  hash: {clip_hash(all_clip)}")
            print(f"  previous_sql hash: {clip_hash(prev_sql)}")
            print(f"  same as previous? {clip_hash(all_clip) == clip_hash(prev_sql)}")
            print(f"  monaco == pbpaste? {clip_hash(monaco) == clip_hash(sys_clip)}")
            print(f"  first 80 pbpaste: {sys_clip[:80]!r}")

            prev_sql = all_clip or monaco
            prev_fp = fp

        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
