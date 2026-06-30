"""Reuse the same Chrome tab instead of opening new tabs."""

from __future__ import annotations

import subprocess


def chrome_navigate_same_tab(url: str) -> bool:
    """Navigate the front Chrome window's active tab (no new tab)."""
    script = f'''
tell application "Google Chrome"
  if (count of windows) = 0 then
    make new window
  end if
  set URL of active tab of front window to "{url}"
  activate
end tell
'''
    try:
        subprocess.run(["osascript", "-e", script], check=True, capture_output=True, text=True)
        return True
    except subprocess.CalledProcessError:
        return False


def chrome_open_or_same_tab(url: str) -> None:
    if not chrome_navigate_same_tab(url):
        subprocess.run(["open", "-a", "Google Chrome", url], check=False)
