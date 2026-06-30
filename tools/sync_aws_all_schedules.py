#!/usr/bin/env python3
"""
AWS Scheduled queries — fetch SQL via Copy → clipboard → save.

Modes:
  default     — panel search, same tab (search → back → next)
  --batch N   — open N tabs in parallel (load together), Copy/save one-by-one
                (clipboard is shared — true simultaneous Copy is not possible)
"""

from __future__ import annotations

import hashlib
import json
import sys
from datetime import datetime

from pathlib import Path

from aws_console_urls import AWS_REGION, BASE, SCHEDULES_LIST_URL, schedule_detail_url
from aws_schedules_panel import (
    back_to_schedules_list,
    collect_all_via_pagination,
    ensure_schedules_list,
    name_to_console_url,
    search_and_open_job,
    slugify,
)
from sync_aws_scheduled_sql import (
    clear_clipboard,
    connect_browser_context,
    fetch_sql_from_page,
    logged_in,
    wait_for_schedule_ready,
)
from paths import AWS

CONSOLE = f"https://{AWS_REGION}.console.aws.amazon.com"
LIST_JSON = AWS / "schedule_list.json"
LIST_TXT = AWS / "console_links.txt"
PROGRESS = AWS / ".sql_fetch_progress.json"
SQL_DIR = AWS / "sql"
PAUSE_MS = 1500


def sql_file_id(name: str) -> str:
    base = slugify(name)
    tag = hashlib.md5(name.encode()).hexdigest()[:6]
    return f"{base}--{tag}"


def step(msg: str) -> None:
    print(f"\n{'=' * 64}\n{msg}\n{'=' * 64}", flush=True)


def info(msg: str) -> None:
    print(f"  → {msg}", flush=True)


def build_list(page) -> dict:
    step("STEP 1 — Scheduled queries (193+): paginate & collect ALL links")
    page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=120_000)
    names, _ = collect_all_via_pagination(page, info_fn=info)

    jobs = [
        {
            "name": name,
            "id": slugify(name),
            "file_id": sql_file_id(name),
            "console_url": name_to_console_url(name),
        }
        for name in names
    ]

    synced = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    payload = {"synced_at": synced, "total": len(jobs), "jobs": jobs}
    AWS.mkdir(parents=True, exist_ok=True)
    LIST_JSON.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf-8")
    step(f"LIST DONE — {len(jobs)} schedules")
    return payload


def normalize_console_url(job: dict) -> str:
    raw = (job.get("console_url") or "").strip()
    name = job["name"]
    if raw.startswith("http"):
        return raw
    if raw.startswith("#/"):
        return BASE + raw
    return schedule_detail_url(name)


def normalize_jobs(jobs: list[dict]) -> list[dict]:
    out = []
    for job in jobs:
        j = dict(job)
        j["console_url"] = normalize_console_url(j)
        j["file_id"] = j.get("file_id") or sql_file_id(j["name"])
        out.append(j)
    return out


def sql_header(job: dict) -> str:
    return "\n".join(
        [
            "-- AWS Redshift scheduled query",
            f"-- job_name: {job['name']}",
            f"-- console_url: {job.get('console_url', '')}",
            f"-- fetched_at: {datetime.now():%Y-%m-%d %H:%M:%S}",
            "--",
            "",
        ]
    )


def already_saved(job: dict, prog: dict) -> bool:
    fid = job["file_id"]
    out = SQL_DIR / f"{fid}.sql"
    if prog["fetched"].get(fid):
        return True
    if out.is_file() and out.stat().st_size > 80:
        body = out.read_text(encoding="utf-8", errors="replace")
        if any(kw in body.upper() for kw in ("SELECT", "INSERT", "CREATE", "CALL", "WITH", "BEGIN")):
            return True
    return False


def open_job_via_panel(page, job: dict) -> None:
    """Search + click on Schedules list — same tab, no direct URL."""
    search_and_open_job(page, job["name"], info_fn=info)
    wait_for_schedule_ready(page, job["name"])


def open_job_direct(page, job: dict) -> None:
    """Direct schedule detail URL (fallback when panel search fails)."""
    url = job["console_url"]
    info(f"direct URL → {url}")
    page.goto(url, wait_until="domcontentloaded", timeout=90_000)
    page.wait_for_timeout(5000)
    if page.locator("text=Schedule not found").count():
        raise RuntimeError("schedule not found at direct URL")
    wait_for_schedule_ready(page, job["name"])


def fetch_one(page, job: dict, prog: dict, previous_sql: str, use_direct: bool = False) -> tuple[bool, str]:
    name = job["name"]
    try:
        if use_direct:
            open_job_direct(page, job)
        else:
            open_job_via_panel(page, job)
        sql = copy_save_clear(page, job, previous_sql)
        out = save_sql(job, sql, prog)
        info(f"saved {len(sql)} chars → aws/sql/{out.name}")
        if not use_direct:
            back_to_schedules_list(page, info_fn=info)
        clear_clipboard(page)
        return True, sql
    except Exception as exc:
        prog["failed"][job["file_id"]] = str(exc)
        info(f"FAILED {name}: {exc}")
        clear_clipboard(page)
        if not use_direct:
            try:
                back_to_schedules_list(page, info_fn=info)
            except Exception:
                ensure_schedules_list(page, info_fn=info)
        return False, previous_sql


def copy_save_clear(page, job: dict, previous_sql: str) -> str:
    clear_clipboard(page)
    sql = fetch_sql_from_page(page, previous_sql=previous_sql, clear_first=True, job_name=job["name"])
    if not sql:
        raise RuntimeError("clipboard unchanged after Copy")
    clear_clipboard(page)
    return sql


def save_sql(job: dict, sql: str, prog: dict) -> Path:
    fid = job["file_id"]
    out = SQL_DIR / f"{fid}.sql"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(sql_header(job) + sql + "\n", encoding="utf-8")
    prog["fetched"][fid] = datetime.now().isoformat(timespec="seconds")
    prog["failed"].pop(fid, None)
    return out


def fetch_sequential(page, jobs: list[dict], prog: dict, resume: bool, use_direct: bool = False) -> tuple[int, int, int]:
    ok = fail = skip = 0
    previous_sql = ""
    if not use_direct:
        ensure_schedules_list(page, info_fn=info)

    for i, job in enumerate(jobs, 1):
        if resume and already_saved(job, prog):
            skip += 1
            continue

        step(f"[{i}/{len(jobs)}] {job['name']}")
        success, previous_sql = fetch_one(page, job, prog, previous_sql, use_direct=use_direct)
        if success:
            ok += 1
        else:
            fail += 1
        PROGRESS.write_text(json.dumps(prog, indent=2), encoding="utf-8")
        page.wait_for_timeout(PAUSE_MS)

    return ok, fail, skip


def fetch_batched(
    context,
    main_page,
    jobs: list[dict],
    prog: dict,
    resume: bool,
    batch_size: int,
) -> tuple[int, int, int]:
    """
    Multi-tab batch: load N schedule pages in parallel, then Copy/save sequentially.
    macOS has one pasteboard — Copy must run one tab at a time.
    """
    ok = fail = skip = 0
    previous_sql = ""
    pending = [j for j in jobs if not (resume and already_saved(j, prog))]
    skip = len(jobs) - len(pending)
    batch_size = max(2, min(batch_size, 10))

    info(f"multi-tab batch={batch_size}: parallel LOAD, sequential Copy (one pasteboard)")

    for batch_start in range(0, len(pending), batch_size):
        batch = pending[batch_start : batch_start + batch_size]
        batch_num = batch_start // batch_size + 1
        total_batches = (len(pending) + batch_size - 1) // batch_size
        step(f"BATCH {batch_num}/{total_batches} — opening {len(batch)} tab(s) in parallel")

        loaded: list[tuple] = []
        for job in batch:
            tab = context.new_page()
            info(f"  tab load → {job['name'][:55]}…")
            try:
                tab.goto(job["console_url"], wait_until="domcontentloaded", timeout=90_000)
                wait_for_schedule_ready(tab, job["name"])
                loaded.append((tab, job))
            except Exception as exc:
                prog["failed"][job["file_id"]] = f"tab load: {exc}"
                fail += 1
                info(f"  load FAILED: {exc}")
                tab.close()

        info(f"  {len(loaded)} tab(s) ready — Copy/save one at a time …")
        for tab, job in loaded:
            step(f"copy/save → {job['name']}")
            try:
                tab.bring_to_front()
                tab.wait_for_timeout(500)
                sql = copy_save_clear(tab, job, previous_sql)
                out = save_sql(job, sql, prog)
                previous_sql = sql
                ok += 1
                info(f"saved {len(sql)} chars → aws/sql/{out.name}")
            except Exception as exc:
                fail += 1
                prog["failed"][job["file_id"]] = str(exc)
                info(f"FAILED: {exc}")
                clear_clipboard(tab)
            finally:
                tab.close()
                PROGRESS.write_text(json.dumps(prog, indent=2), encoding="utf-8")

        main_page.wait_for_timeout(PAUSE_MS)

    return ok, fail, skip


RETRY_LIST = AWS / "retry_jobs.json"


def load_retry_names(args: list[str]) -> list[str] | None:
    for i, a in enumerate(args):
        if a == "--retry-list" and i + 1 < len(args):
            data = json.loads(Path(args[i + 1]).read_text())
            return data if isinstance(data, list) else data.get("names", [])
    if "--retry-9" in args and RETRY_LIST.is_file():
        return json.loads(RETRY_LIST.read_text())
    return None


def fetch_all_sql(
    page,
    context,
    jobs: list[dict],
    resume: bool,
    failed_only: bool,
    start_at: int,
    limit: int | None,
    batch_size: int,
    retry_names: list[str] | None = None,
    use_direct: bool = False,
) -> None:
    mode = f"batch={batch_size} tabs (parallel load)" if batch_size > 1 else (
        "direct URL" if use_direct else "panel search, same tab"
    )
    step(f"STEP 2 — Fetch SQL for {len(jobs)} schedules ({mode}) → aws/sql/")
    SQL_DIR.mkdir(parents=True, exist_ok=True)

    prog = {"fetched": {}, "failed": {}}
    if PROGRESS.is_file():
        prog = json.loads(PROGRESS.read_text())

    if failed_only:
        failed_ids = set(prog.get("failed") or {})
        jobs = [j for j in jobs if j.get("file_id") in failed_ids or j["id"] in failed_ids]
        info(f"retrying {len(jobs)} failed job(s)")

    if retry_names:
        name_set = set(retry_names)
        jobs = [j for j in jobs if j["name"] in name_set]
        info(f"retry-list → {len(jobs)} job(s)")
        for j in jobs:
            prog["failed"][j["file_id"]] = "retry"
            prog["fetched"].pop(j["file_id"], None)
            out = SQL_DIR / f"{j['file_id']}.sql"
            if out.is_file():
                out.unlink()

    if start_at > 1:
        jobs = jobs[start_at - 1 :]
        info(f"starting at job #{start_at}")

    if limit:
        jobs = jobs[:limit]
        info(f"limit → {limit} job(s)")

    if batch_size > 1:
        ok, fail, skip = fetch_batched(context, page, jobs, prog, resume, batch_size)
    else:
        ok, fail, skip = fetch_sequential(page, jobs, prog, resume, use_direct=use_direct)

    step("SQL FETCH DONE")
    info(f"OK: {ok}  Failed: {fail}  Skipped: {skip}")
    info(f"Files in aws/sql/: {len(list(SQL_DIR.glob('*.sql')))}")


def parse_int_arg(args: list[str], flags: tuple[str, ...]) -> int | None:
    for i, a in enumerate(args):
        if a in flags and i + 1 < len(args):
            return int(args[i + 1])
        for f in flags:
            if a.startswith(f + "="):
                return int(a.split("=", 1)[1])
    return None


def main() -> int:
    args = sys.argv[1:]
    list_only = "--list-only" in args or "-l" in args
    fetch_only = "--fetch-sql" in args or "-f" in args
    resume = "--resume" in args or "-r" in args
    failed_only = "--failed-only" in args
    prefer_cdp = "--cdp" in args
    start_at = parse_int_arg(args, ("--start", "-s")) or 1
    limit = parse_int_arg(args, ("--limit", "-n"))
    batch_size = parse_int_arg(args, ("--batch", "--tabs", "-b")) or 1
    batch_size = max(1, min(batch_size, 10))
    use_direct = "--direct" in args
    retry_names = load_retry_names(args)
    do_list = not fetch_only
    do_fetch = not list_only

    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        sys.exit("pip3 install playwright && python3 -m playwright install chrome")

    with sync_playwright() as p:
        context, browser, _ = connect_browser_context(
            p, prefer_cdp=prefer_cdp, multi_tab=(batch_size > 1)
        )
        page = context.pages[0] if context.pages else context.new_page()
        jobs: list[dict] = []

        if do_fetch:
            page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=120_000)
            page.wait_for_timeout(3000)
            if not logged_in(page):
                step("Log into AWS in the Chrome window, then press ENTER")
                input()
                page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=120_000)

        if do_list:
            jobs = build_list(page)["jobs"]

        if do_fetch:
            if not jobs:
                if not LIST_JSON.is_file():
                    sys.exit("No list yet — run: python3 sync_aws_all_schedules.py --list-only")
                jobs = json.loads(LIST_JSON.read_text()).get("jobs") or []
            jobs = normalize_jobs(jobs)
            fetch_all_sql(
                page, context, jobs,
                resume=False if retry_names else resume,
                failed_only=failed_only and not retry_names,
                start_at=start_at, limit=limit, batch_size=batch_size,
                retry_names=retry_names,
                use_direct=use_direct,
            )

        browser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
