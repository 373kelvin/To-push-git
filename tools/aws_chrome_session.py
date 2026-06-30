"""Read AWS SSO session from your normal Chrome (browser-cookie3)."""

from __future__ import annotations

import sys


def load_aws_cookies() -> list[dict]:
    """Cookies from Chrome for AWS / Amazon sign-in domains."""
    try:
        import browser_cookie3
    except ImportError:
        return []

    try:
        jar = browser_cookie3.chrome()
    except Exception as exc:
        print(f"  → Could not read Chrome cookies: {exc}", flush=True)
        print("  → Open AWS in Chrome and log in first, then retry.", flush=True)
        return []

    out: list[dict] = []
    seen: set[tuple[str, str, str]] = set()
    for c in jar:
        dom = c.domain or ""
        if not any(x in dom for x in ("amazon.com", "aws.amazon.com", "aws.dev")):
            continue
        key = (c.name, dom, c.path or "/")
        if key in seen:
            continue
        seen.add(key)
        entry: dict = {
            "name": c.name,
            "value": c.value,
            "domain": dom,
            "path": c.path or "/",
        }
        if c.expires:
            entry["expires"] = float(c.expires)
        if c.secure:
            entry["secure"] = True
        out.append(entry)
    return out


def cookie_hint(count: int) -> None:
    if count >= 5:
        print(f"  → Loaded {count} AWS cookies from your Chrome", flush=True)
    else:
        print(f"  → Only {count} AWS cookies found — log into AWS in Chrome first", flush=True)


def require_cookies(min_count: int = 3) -> list[dict]:
    cookies = load_aws_cookies()
    cookie_hint(len(cookies))
    if len(cookies) < min_count:
        sys.exit(
            "\nNo AWS session in Chrome.\n"
            "1. Open Chrome → log into AWS SSO\n"
            "2. Visit cluster Schedules page once\n"
            "3. Run this script again\n"
        )
    return cookies
