#!/usr/bin/env python3
"""
Visit each AWS scheduled-query detail page and save real SQL.

Uses YOUR Chrome SSO — not a blank automation profile.

Usage:
  python3 sync_aws_scheduled_sql.py --limit 3     # test (Chrome cookies)
  python3 sync_aws_scheduled_sql.py --resume      # all jobs, skip done
  python3 sync_aws_scheduled_sql.py --cdp         # attach to Chrome on port 9222

Best if cookies fail:
  ./start_chrome_aws.sh                           # quit Chrome first, then run
  python3 sync_aws_scheduled_sql.py --cdp --resume
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import sys
import time
from datetime import datetime
from pathlib import Path

from aws_catalog import aws_file_path
from aws_chrome_session import load_aws_cookies, require_cookies
from aws_console_urls import AWS_REGION, SCHEDULES_LIST_URL, schedule_detail_url
from clipboard_utils import (
    clear_all_clipboards,
    clip_hash,
    read_clipboard,
    wait_for_clipboard_change,
)
from paths import AWS, AWS_CATALOG
PAUSE_SEC = 2.0
CONSOLE_ORIGIN = f"https://{AWS_REGION}.console.aws.amazon.com"


def step(msg: str) -> None:
    print(f"\n{'=' * 64}\n{msg}\n{'=' * 64}", flush=True)


def info(msg: str) -> None:
    print(f"  → {msg}", flush=True)


def single_tab(context, block_popups: bool = True):
    while len(context.pages) > 1:
        context.pages[-1].close()
    page = context.pages[0] if context.pages else context.new_page()
    if block_popups:

        def _close_popup(new_page):
            if new_page != page:
                try:
                    new_page.close()
                except Exception:
                    pass

        context.on("page", _close_popup)
    return page


def try_cdp(playwright, port: str):
    try:
        browser = playwright.chromium.connect_over_cdp(f"http://127.0.0.1:{port}")
        ctx = browser.contexts[0]
        page = single_tab(ctx, block_popups=True)
        info(f"Attached to YOUR Chrome (port {port}) — same tab, your SSO")
        return page, browser, "cdp"
    except Exception as exc:
        info(f"CDP port {port} not available ({exc})")
        return None, None, None


def connect_with_chrome_cookies(playwright):
    cookies = require_cookies()
    browser = playwright.chromium.launch(channel="chrome", headless=False)
    context = browser.new_context(viewport={"width": 1500, "height": 950})
    context.grant_permissions(
        ["clipboard-read", "clipboard-write"],
        origin=CONSOLE_ORIGIN,
    )
    page = context.new_page()
    page.goto(CONSOLE_ORIGIN, wait_until="domcontentloaded", timeout=60_000)
    context.add_cookies(cookies)
    info("Injected AWS cookies from your Chrome — one tab, no separate SSO")
    return page, browser, "cookies"


def connect_browser_context(playwright, prefer_cdp: bool = False, multi_tab: bool = False):
    """Return (context, browser, mode). multi_tab=True keeps extra pages open for batches."""
    port = os.environ.get("CHROME_CDP_PORT", "9222")
    if prefer_cdp or True:
        try:
            browser = playwright.chromium.connect_over_cdp(f"http://127.0.0.1:{port}")
            ctx = browser.contexts[0]
            if not multi_tab:
                while len(ctx.pages) > 1:
                    ctx.pages[-1].close()
            info(f"Attached to YOUR Chrome (port {port})")
            return ctx, browser, "cdp"
        except Exception as exc:
            info(f"CDP port {port} not available ({exc})")

    cookies = require_cookies()
    browser = playwright.chromium.launch(channel="chrome", headless=False)
    ctx = browser.new_context(viewport={"width": 1500, "height": 950})
    ctx.grant_permissions(["clipboard-read", "clipboard-write"], origin=CONSOLE_ORIGIN)
    page = ctx.new_page()
    page.goto(CONSOLE_ORIGIN, wait_until="domcontentloaded", timeout=60_000)
    ctx.add_cookies(cookies)
    info("Injected AWS cookies from your Chrome")
    return ctx, browser, "cookies"


def connect_page(playwright, prefer_cdp: bool):
    ctx, browser, mode = connect_browser_context(playwright, prefer_cdp=prefer_cdp, multi_tab=False)
    page = ctx.pages[0] if ctx.pages else ctx.new_page()
    return page, browser, mode


def logged_in(page) -> bool:
    url = (page.url or "").lower()
    if "signin" in url or "login" in url or "portal.sso" in url:
        return False
    try:
        body = page.inner_text("body", timeout=5000).lower()
        if "sign in" in body[:500] and "scheduled" not in body:
            return False
    except Exception:
        pass
    return True


def load_catalog() -> dict:
    if not AWS_CATALOG.is_file():
        sys.exit(f"No catalog: {AWS_CATALOG}\nRun: python3 sync_aws_scheduled.py")
    return json.loads(AWS_CATALOG.read_text(encoding="utf-8"))


def load_progress() -> dict:
    if PROGRESS_PATH.is_file():
        return json.loads(PROGRESS_PATH.read_text(encoding="utf-8"))
    return {"fetched": {}, "failed": {}}


def save_progress(prog: dict) -> None:
    AWS.mkdir(parents=True, exist_ok=True)
    PROGRESS_PATH.write_text(json.dumps(prog, indent=2), encoding="utf-8")


def sql_file_path(job: dict) -> Path:
    return aws_file_path(job)


def metadata_header(job: dict) -> str:
    return "\n".join(
        [
            "-- AWS Redshift scheduled query",
            f"-- job_name: {job['name']}",
            f"-- status: {job.get('status', 'unknown')}",
            f"-- last_status: {job.get('last_status', '')}",
            f"-- console_url: {job.get('console_url', '')}",
            f"-- fetched_at: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
            "--",
        ]
    )


def extract_sql_js() -> str:
    """Read Query statement editor text — no Copy button (avoids 'Copied' spam)."""
    return """
    async () => {
      const sleep = ms => new Promise(r => setTimeout(r, ms));

      function readEditor(root) {
        if (!root) return '';
        const scrollable = root.querySelector('.monaco-scrollable-element');
        if (scrollable) {
          scrollable.scrollTop = scrollable.scrollHeight;
        }
        const lines = root.querySelectorAll('.view-line');
        if (lines.length) {
          return Array.from(lines).map(x => x.textContent || '').join('\\n');
        }
        const aceLines = root.querySelectorAll('.ace_line');
        if (aceLines.length) {
          return Array.from(aceLines).map(x => x.textContent || '').join('\\n');
        }
        return '';
      }

      let target = null;
      for (const h of document.querySelectorAll('h1,h2,h3,h4,h5,h6,span,div,label,p')) {
        const t = (h.textContent || '').trim();
        if (t === 'Query statement') {
          let el = h.parentElement;
          for (let i = 0; i < 12 && el; i++) {
            target = el.querySelector('.monaco-editor') || el.querySelector('.ace_editor');
            if (target) break;
            el = el.parentElement;
          }
          if (target) break;
        }
      }
      if (!target) {
        target = document.querySelector('.monaco-editor') || document.querySelector('.ace_editor');
      }
      if (!target) return '';

      await sleep(400);
      let text = readEditor(target);
      const scrollable = target.querySelector('.monaco-scrollable-element');
      if (scrollable && scrollable.scrollHeight > scrollable.clientHeight) {
        for (let y = 0; y <= scrollable.scrollHeight; y += 400) {
          scrollable.scrollTop = y;
          await sleep(80);
        }
        text = readEditor(target);
      }
      return text;
    }
    """


EDITOR_FP_JS = """
() => {
  const lines = document.querySelectorAll('.monaco-editor .view-line');
  if (!lines.length) return '';
  const head = Array.from(lines).slice(0, 4).map(l => (l.textContent || '').trim()).join('|');
  return lines.length + '::' + head;
}
"""


def editor_fingerprint(page) -> str:
    try:
        return page.evaluate(EDITOR_FP_JS) or ""
    except Exception:
        return ""


def wait_for_editor_change(page, old_fp: str, timeout_ms: int = 25_000) -> str:
    """Wait until Monaco editor content changes (SPA keeps old SQL until this flips)."""
    deadline = time.time() + timeout_ms / 1000
    while time.time() < deadline:
        page.wait_for_timeout(350)
        fp = editor_fingerprint(page)
        if fp and fp != old_fp:
            page.wait_for_timeout(1000)
            return fp
    return editor_fingerprint(page)


def wait_for_schedule_ready(page, job_name: str, old_editor_fp: str = "") -> str:
    """Wait for Query statement + editor content to match this schedule."""
    page.wait_for_selector("text=Query statement", timeout=45_000)
    short = job_name.split("-", 3)[-1] if job_name.count("-") >= 3 else job_name
    for _ in range(25):
        page.wait_for_timeout(400)
        try:
            body = page.inner_text("body", timeout=3000)
            if job_name in body or short in body:
                break
        except Exception:
            pass
    if old_editor_fp:
        return wait_for_editor_change(page, old_editor_fp)
    page.wait_for_timeout(1500)
    return editor_fingerprint(page)


def _copy_button(page):
    header = page.get_by_text("Query statement", exact=True).first
    section = header.locator(
        "xpath=ancestor::div[contains(@class,'awsui') or contains(@class,'panel')][1]"
    )
    btn = section.get_by_role("button", name=re.compile(r"^Copy$", re.I))
    if not btn.count():
        btn = header.locator("xpath=following::button[normalize-space()='Copy'][1]")
    return btn.first if btn.count() else None


def clear_clipboard(page) -> None:
    """Clear macOS pasteboard + browser clipboard."""
    clear_all_clipboards(page)
    page.wait_for_timeout(300)


def sql_plausible_for_job(job_name: str, sql: str) -> bool:
    """Reject obvious SPA stale copies (e.g. LK1 CALL on a non-LK1 schedule)."""
    name = job_name.lower()
    body = sql.lower()
    if "sp_refresh_lk1" in body or ("ob_data_prep" in body and "lk1" in body):
        return "lk1" in name
    if "appflyers" in body and "appflyer" not in name:
        return False
    if "channel_wise" in body and "channel" not in name:
        return False
    return True


def copy_sql_to_clipboard(page) -> None:
    """Single Copy click on Query statement section."""
    page.wait_for_selector("text=Query statement", timeout=45_000)
    copy = _copy_button(page)
    if not copy:
        raise RuntimeError("Copy button not found")
    copy.scroll_into_view_if_needed(timeout=5000)
    copy.click(timeout=8000)


def fetch_sql_from_page(page, *, previous_sql: str = "", clear_first: bool = False, job_name: str = "") -> str:
    """
    Copy → poll macOS pbpaste until text CHANGES from previous_sql.
    SPA often keeps old SQL in editor for 2–5s after navigation — retry reload if stale.
    """
    page.wait_for_selector("text=Query statement", timeout=45_000)
    baseline = previous_sql or ""

    for attempt in range(3):
        if clear_first or attempt:
            clear_clipboard(page)
        page.wait_for_timeout(4000 if attempt == 0 else 2500)

        copy_sql_to_clipboard(page)
        sql = wait_for_clipboard_change(page, old_text=baseline, timeout_ms=8000)

        if sql.strip() and len(sql.strip()) >= 5:
            page.wait_for_timeout(400)
            again = read_clipboard(page)
            if again.strip() == sql.strip():
                candidate = sql.strip()
            else:
                candidate = again.strip()
            jn = job_name or page.evaluate(
                "() => { const m = location.hash.match(/schedule=([^&]+)/); return m ? decodeURIComponent(m[1]) : ''; }"
            )
            if not jn or sql_plausible_for_job(jn, candidate):
                return candidate
            info(f"  wrong SQL for {jn[:55]} — reload …")
            sql = ""

        info(f"  clipboard still stale (attempt {attempt + 1}/3) — reloading page …")
        page.reload(wait_until="domcontentloaded", timeout=90_000)
        page.wait_for_selector("text=Query statement", timeout=45_000)

    # last resort: monaco DOM
    sql = page.evaluate(extract_sql_js())
    if sql and len(sql.strip()) >= 5 and clip_hash(sql) != clip_hash(baseline):
        return sql.strip()

    return ""


def wait_for_schedule_list(page) -> None:
    page.wait_for_selector("text=Scheduled queries", timeout=30_000)
    page.wait_for_timeout(2000)
    # scroll to load lazy rows
    for _ in range(8):
        page.evaluate("window.scrollTo(0, document.body.scrollHeight)")
        page.wait_for_timeout(600)


def scheduled_queries_panel(page):
    return page.locator(
        "xpath=//*[contains(normalize-space(.), 'Scheduled queries') "
        "and contains(., '+') "
        "and not(contains(., 'Resize schedules')) "
        "and not(contains(., 'Pause and resume'))]"
    ).first


def open_schedule_from_list(page, job_name: str) -> None:
    """Click schedule row inside Scheduled queries panel only."""
    page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=90_000)
    wait_for_schedule_list(page)

    panel = scheduled_queries_panel(page)
    panel.wait_for(state="visible", timeout=30_000)

    row = panel.locator(
        f"a:has-text('{job_name}'), [role='row']:has-text('{job_name}'), tr:has-text('{job_name}')"
    )
    if not row.count():
        short = job_name.split("-", 3)[-1] if job_name.count("-") >= 3 else job_name
        row = panel.locator(f"a:has-text('{short}'), tr:has-text('{short}')")
    if not row.count():
        raise RuntimeError(f"not in Scheduled queries list: {job_name}")

    row.first.click(timeout=10_000)
    page.wait_for_timeout(2000)
    wait_for_schedule_ready(page, job_name)


def open_schedule_page(page, url: str, job_name: str) -> None:
    """Try list click first; fall back to direct URL only if list fails."""
    try:
        open_schedule_from_list(page, job_name)
        return
    except Exception as exc:
        info(f"List navigation failed ({exc}) — trying direct URL …")
    for attempt in range(2):
        page.goto(url, wait_until="domcontentloaded", timeout=90_000)
        page.wait_for_timeout(2500)
        if page.locator("text=Schedule not found").count():
            if attempt == 1:
                raise RuntimeError(f"schedule not found for {job_name}")
            continue
        try:
            wait_for_schedule_ready(page, job_name)
            return
        except Exception:
            if attempt == 1:
                raise
            page.reload(wait_until="domcontentloaded", timeout=90_000)


def run_fetch(jobs: list[dict], resume: bool, limit: int | None, prefer_cdp: bool) -> int:
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        sys.exit("Install: pip3 install playwright && python3 -m playwright install chrome")

    prog = load_progress()
    if limit:
        jobs = jobs[:limit]

    ok = fail = skipped = 0

    with sync_playwright() as p:
        step("Using YOUR Chrome session (not a blank SSO window)")
        page, browser, mode = connect_page(p, prefer_cdp=prefer_cdp)

        step("Warm-up — Schedules page (same tab)")
        page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=120_000)
        page.wait_for_timeout(4000)

        if not logged_in(page):
            if mode == "cdp":
                info("Not logged in — complete SSO in the Chrome window, then press ENTER")
                input()
                page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=120_000)
            else:
                step("SSO failed with cookies alone")
                info("Option A: Quit Chrome, run ./start_chrome_aws.sh, log in, then:")
                info("         python3 sync_aws_scheduled_sql.py --cdp --limit 3")
                info("Option B: Stay logged in in normal Chrome and use --cdp after start_chrome_aws.sh")
                if mode != "cdp":
                    browser.close()
                return 1

        total = len(jobs)
        last_sql_hash = ""

        for i, job in enumerate(jobs, 1):
            jid = job["id"]
            name = job["name"]
            url = job.get("console_url") or schedule_detail_url(name)
            out = sql_file_path(job)

            if resume and prog["fetched"].get(jid):
                skipped += 1
                continue
            if resume and out.is_file():
                text = out.read_text(encoding="utf-8", errors="replace")
                body = text.split("--\n\n", 1)[-1] if "--\n\n" in text else text
                if len(body.strip()) > 40 and re.search(
                    r"\b(SELECT|INSERT|UPDATE|DELETE|CREATE|TRUNCATE|WITH)\b", body, re.I
                ):
                    skipped += 1
                    prog["fetched"].setdefault(jid, datetime.now().isoformat(timespec="seconds"))
                    continue

            step(f"[{i}/{total}] {name}")
            info("via cluster Schedules list → click row (same tab)")

            try:
                open_schedule_page(page, url, name)
                if not logged_in(page):
                    raise RuntimeError("SSO expired — log in in Chrome and run with --cdp")
                sql = fetch_sql_from_page(page)
                if not sql:
                    raise RuntimeError("no SQL in Query statement editor")

                sql_hash = hashlib.sha256(sql.encode()).hexdigest()[:16]
                if sql_hash == last_sql_hash:
                    info("Stale SQL detected — reloading page once …")
                    open_schedule_page(page, url, name)
                    sql = fetch_sql_from_page(page)
                    sql_hash = hashlib.sha256(sql.encode()).hexdigest()[:16]
                    if sql_hash == last_sql_hash:
                        raise RuntimeError("same SQL as previous job after reload")
                last_sql_hash = sql_hash

                out.parent.mkdir(parents=True, exist_ok=True)
                out.write_text(metadata_header(job) + "\n\n" + sql + "\n", encoding="utf-8")
                prog["fetched"][jid] = datetime.now().isoformat(timespec="seconds")
                prog["failed"].pop(jid, None)
                ok += 1
                info(f"saved {len(sql)} chars → {out.name}")
            except Exception as exc:
                fail += 1
                prog["failed"][jid] = str(exc)
                info(f"FAILED: {exc}")

            save_progress(prog)
            page.wait_for_timeout(int(PAUSE_SEC * 1000))

        if mode != "cdp":
            browser.close()

    cat = load_catalog()
    by_id = {j["id"]: j for j in cat.get("jobs") or []}
    for job in jobs:
        if job["id"] in prog["fetched"]:
            by_id[job["id"]]["sql_available"] = True
    cat["jobs"] = list(by_id.values())
    cat["sql_fetched_at"] = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    cat["sql_fetched_count"] = sum(1 for j in cat["jobs"] if j.get("sql_available"))
    AWS_CATALOG.write_text(json.dumps(cat, indent=2, ensure_ascii=False), encoding="utf-8")

    step("DONE")
    info(f"OK: {ok}  Failed: {fail}  Skipped: {skipped}")
    return 0 if fail == 0 else 1


def main() -> int:
    args = sys.argv[1:]
    resume = "--resume" in args or "-r" in args
    prefer_cdp = "--cdp" in args or "--same-chrome" in args
    limit = None
    for i, a in enumerate(args):
        if a in ("--limit", "-n") and i + 1 < len(args):
            limit = int(args[i + 1])

    jobs = load_catalog().get("jobs") or []
    if not jobs:
        sys.exit("catalog.json has no jobs")
    return run_fetch(jobs, resume=resume, limit=limit, prefer_cdp=prefer_cdp)


if __name__ == "__main__":
    sys.exit(main())
