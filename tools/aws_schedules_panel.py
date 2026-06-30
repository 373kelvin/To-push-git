"""Scrape Scheduled queries (193+) panel — uses pagination, not scroll/search."""

from __future__ import annotations

import re

from aws_console_urls import AWS_REGION, SCHEDULES_LIST_URL, schedule_detail_url

CONSOLE = f"https://{AWS_REGION}.console.aws.amazon.com"

SCRAPE_JS = """
(panel) => {
  const names = new Set();
  const links = {};
  const re = /(QS-analytic-[a-f0-9]+-[A-Za-z0-9_.-]+|QS-analytics-prod-bi-[A-Za-z0-9_.-]+)/g;
  const add = (name) => { if (name) names.add(name); };

  panel.querySelectorAll('table tbody tr, [role="row"]').forEach(row => {
    const t = row.innerText || '';
    let m;
    while ((m = re.exec(t))) add(m[1]);
  });
  panel.querySelectorAll('a').forEach(a => {
    const t = (a.innerText || '').trim();
    const h = a.getAttribute('href') || '';
    if (/^QS[-_]/.test(t)) { add(t); if (h) links[t] = h; }
    const m2 = h.match(/schedule=([A-Za-z0-9_%.-]+)/);
    if (m2) add(decodeURIComponent(m2[1].replace(/\\+/g, ' ')));
  });
  return { names: Array.from(names).sort(), links };
}
"""


def scheduled_queries_panel(page):
    return page.locator(
        "xpath=//*[contains(normalize-space(.), 'Scheduled queries') "
        "and contains(., '+') "
        "and not(contains(., 'Resize schedules')) "
        "and not(contains(., 'Pause and resume'))]"
    ).first


def scrape_panel(page) -> tuple[list[str], dict[str, str]]:
    panel = scheduled_queries_panel(page)
    data = panel.evaluate(SCRAPE_JS, panel)
    return data.get("names") or [], data.get("links") or {}


def expected_count(page) -> int:
    try:
        panel = scheduled_queries_panel(page)
        t = panel.inner_text(timeout=5000)
        m = re.search(r"Scheduled queries\s*\((\d+)\+", t, re.I)
        if m:
            n = int(m.group(1))
            return n if n > 0 else 193
    except Exception:
        pass
    return 193


def pagination_next_button(page):
    """Next page button inside Scheduled queries panel only."""
    panel = scheduled_queries_panel(page)
    return panel.locator('button[aria-label="Next page"]')


def current_page_info(page) -> str:
    panel = scheduled_queries_panel(page)
    t = panel.inner_text(timeout=3000)
    m = re.search(r"Page\s+(\d+)\s+of\s+(\d+)", t, re.I)
    return f"page {m.group(1)}/{m.group(2)}" if m else "page ?"


def collect_all_via_pagination(page, info_fn=print) -> tuple[list[str], dict[str, str]]:
    """
    Walk every pagination page under Scheduled queries (193+).
    Do NOT type in search box.
    """
    panel = scheduled_queries_panel(page)
    panel.wait_for(state="visible", timeout=60_000)
    page.wait_for_timeout(4000)

    target = expected_count(page)
    info_fn(f"  → Scheduled queries (~{target}+) — clicking pagination (no search) …")

    all_names: set[str] = set()
    all_links: dict[str, str] = {}
    page_num = 0
    max_pages = 50

    prev_total = 0
    while page_num < max_pages:
        page_num += 1
        page.wait_for_timeout(1200)
        try:
            names, links = scrape_panel(page)
        except Exception as exc:
            info_fn(f"  → scrape error on page {page_num}: {exc}")
            break

        new_count = 0
        for n in names:
            if n not in all_names:
                all_names.add(n)
                new_count += 1
        all_links.update(links)
        info_fn(
            f"  → {current_page_info(page)}: +{new_count} new "
            f"({len(all_names)} total collected)"
        )

        if new_count == 0 and page_num > 1:
            info_fn("  → no new rows — done")
            break

        nxt = pagination_next_button(page)
        if not nxt.count():
            info_fn("  → no Next page button — done")
            break
        try:
            if nxt.is_disabled():
                info_fn("  → Next page disabled — done")
                break
        except Exception:
            break
        try:
            nxt.click(timeout=8000)
        except Exception:
            break
        page.wait_for_timeout(1500)
        if len(all_names) == prev_total and page_num > 2:
            break
        prev_total = len(all_names)

    if len(all_names) < target * 0.5:
        info_fn(f"  ⚠ only {len(all_names)} collected (expected ~{target}) — check SSO / list loaded")

    return sorted(all_names), all_links


# backwards compat alias
def wait_for_full_list(page, info_fn=print, **_kwargs) -> list[str]:
    names, _ = collect_all_via_pagination(page, info_fn=info_fn)
    return names


def name_to_console_url(name: str) -> str:
    return schedule_detail_url(name)


def panel_search_input(page):
    panel = scheduled_queries_panel(page)
    return panel.locator(
        "input[placeholder*='Search' i], input[type='search'], input.awsui-input"
    ).first


def wait_for_panel_rows(page, info_fn=None, min_rows: int = 3) -> None:
    """Wait until Scheduled queries table has loaded (same as search_aws_schedules)."""
    for i in range(25):
        page.wait_for_timeout(800)
        try:
            names, _ = scrape_panel(page)
            if info_fn and i % 3 == 0:
                info_fn(f"  … {len(names)} names in Scheduled queries panel")
            if len(names) >= min_rows:
                return
        except Exception:
            pass
        page.evaluate("window.scrollTo(0, document.body.scrollHeight)")


def on_schedules_list(page) -> bool:
    url = page.url or ""
    return "tab=schedules" in url and "schedule-query-details" not in url


def ensure_schedules_list(page, info_fn=None) -> None:
    """Stay on cluster Schedules tab — only goto if we're on a detail page or elsewhere."""
    if on_schedules_list(page):
        try:
            scheduled_queries_panel(page).wait_for(state="visible", timeout=8000)
            return
        except Exception:
            pass
    if info_fn:
        info_fn("  → back to Scheduled queries list (same tab)")
    page.goto(SCHEDULES_LIST_URL, wait_until="domcontentloaded", timeout=90_000)
    page.wait_for_timeout(2000)
    scheduled_queries_panel(page).wait_for(state="visible", timeout=60_000)
    wait_for_panel_rows(page, info_fn=info_fn, min_rows=1)


def clear_panel_search(page) -> None:
    inp = panel_search_input(page)
    inp.click(timeout=5000)
    inp.fill("")
    page.wait_for_timeout(800)


def back_to_schedules_list(page, info_fn=None) -> None:
    """Backtrack from detail → Scheduled queries list (same tab, no new deep link)."""
    if on_schedules_list(page):
        clear_panel_search(page)
        return
    if info_fn:
        info_fn("  → browser back → Scheduled queries list")
    try:
        page.go_back(wait_until="domcontentloaded", timeout=60_000)
        page.wait_for_timeout(2000)
        if on_schedules_list(page):
            clear_panel_search(page)
            return
    except Exception:
        pass
    ensure_schedules_list(page, info_fn=info_fn)
    clear_panel_search(page)


def search_and_open_job(page, job_name: str, info_fn=None) -> None:
    """Search in Scheduled queries panel and click row — no direct URL per job."""
    ensure_schedules_list(page, info_fn=info_fn)
    panel = scheduled_queries_panel(page)

    inp = panel_search_input(page)
    inp.click(timeout=8000)
    inp.fill("")
    page.wait_for_timeout(300)
    if info_fn:
        info_fn(f"  → search panel: {job_name}")
    inp.fill(job_name)
    page.wait_for_timeout(2500)

    names, _ = scrape_panel(page)
    short = job_name.split("-", 3)[-1]
    if job_name not in names and short != job_name and short not in names:
        inp.fill("")
        page.wait_for_timeout(300)
        inp.fill(short)
        page.wait_for_timeout(2500)
        names, _ = scrape_panel(page)

    target = job_name if job_name in names else short
    if target not in names:
        raise RuntimeError(f"not found in panel search: {job_name} (got: {names[:3]})")

    row = panel.locator(f"text={target}").first
    row.click(timeout=10_000)
    page.wait_for_timeout(2000)
    page.wait_for_selector("text=Query statement", timeout=25_000)


def open_job_in_panel(page, job_name: str) -> None:
    """Find job via panel search (legacy alias)."""
    search_and_open_job(page, job_name)


def slugify(name: str, max_len: int = 80) -> str:
    slug = re.sub(r"[^\w\s.-]", "", name.lower())
    slug = re.sub(r"[\s_]+", "-", slug).strip("-")
    return (slug[:max_len] or "job").rstrip("-")
