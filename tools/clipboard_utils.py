"""Clipboard helpers — macOS uses pbpaste/pbcopy (matches AWS Copy button)."""

from __future__ import annotations

import hashlib
import platform
import subprocess
import time


def _run(cmd: list[str], text: str | None = None) -> str:
    try:
        r = subprocess.run(cmd, input=text, capture_output=True, text=True, timeout=5)
        return (r.stdout or "").strip("\n")
    except Exception:
        return ""


def read_system_clipboard() -> str:
    if platform.system() == "Darwin":
        return _run(["pbpaste"])
    return ""


def write_system_clipboard(text: str) -> None:
    if platform.system() == "Darwin":
        subprocess.run(["pbcopy"], input=text, text=True, timeout=5, check=False)


def clear_system_clipboard() -> None:
    write_system_clipboard("")


def read_browser_clipboard(page) -> str:
    try:
        return page.evaluate(
            "async () => { try { return await navigator.clipboard.readText(); } catch(e) { return ''; } }"
        ) or ""
    except Exception:
        return ""


def read_clipboard(page) -> str:
    """Prefer macOS system pasteboard — same as Cmd+V in Notepad."""
    sys_text = read_system_clipboard()
    if sys_text.strip():
        return sys_text
    return read_browser_clipboard(page)


def clear_all_clipboards(page) -> None:
    clear_system_clipboard()
    try:
        page.evaluate(
            "async () => { try { await navigator.clipboard.writeText(''); } catch(e) {} }"
        )
    except Exception:
        pass


def clip_hash(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()[:16]


def wait_for_clipboard_change(
    page,
    *,
    old_text: str,
    timeout_ms: int = 10_000,
    poll_ms: int = 250,
) -> str:
    """Poll until clipboard differs from old_text (proves Copy updated pasteboard)."""
    old_h = clip_hash(old_text)
    deadline = time.time() + timeout_ms / 1000
    last = old_text
    while time.time() < deadline:
        cur = read_clipboard(page)
        if cur.strip() and clip_hash(cur) != old_h:
            return cur
        last = cur
        page.wait_for_timeout(poll_ms)
    return last if last.strip() and clip_hash(last) != old_h else ""
