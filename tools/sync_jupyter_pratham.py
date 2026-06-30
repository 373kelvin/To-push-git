#!/usr/bin/env python3
"""Download PRATHAM folder from company Jupyter using your Chrome login (no token needed)."""

from __future__ import annotations

import json
import sys
import time
from datetime import datetime
from pathlib import Path

import browser_cookie3
import requests

BASE_URL = "https://jupyter-analytics.paytmmoney.com"
REMOTE_ROOT = "PRATHAM"
from paths import JUPYTER, REDASH

LOCAL_ROOT = JUPYTER
SIMILARITY_PATH = REDASH / "catalog" / "similarity.json"
SKIP_NAMES = {".ipynb_checkpoints", "__pycache__"}
MAX_FILE_MB = 200  # skip absurdly large blobs unless needed


def chrome_session() -> tuple[requests.Session, dict]:
    try:
        jar = browser_cookie3.chrome(domain_name="jupyter-analytics.paytmmoney.com")
    except Exception as exc:
        sys.exit(
            "Could not read Chrome cookies. Open Jupyter in Chrome first, then retry.\n"
            f"({exc})"
        )
    xsrf = next((c.value for c in jar if c.name == "_xsrf"), None)
    if not xsrf:
        sys.exit("No Jupyter session in Chrome — open https://jupyter-analytics.paytmmoney.com/tree first.")
    session = requests.Session()
    session.cookies = jar
    headers = {"X-XSRFToken": xsrf}
    return session, headers


def list_dir(session: requests.Session, headers: dict, remote_path: str) -> list[dict]:
    url = f"{BASE_URL}/api/contents/{remote_path}?content=1"
    for attempt in range(3):
        try:
            r = session.get(url, headers=headers, timeout=120)
            r.raise_for_status()
            data = r.json()
            return data.get("content") or []
        except Exception:
            if attempt == 2:
                raise
            time.sleep(2)
    return []


def download_file(session: requests.Session, headers: dict, remote_path: str, local_path: Path) -> None:
    local_path.parent.mkdir(parents=True, exist_ok=True)
    r = session.get(f"{BASE_URL}/files/{remote_path}", headers=headers, timeout=300, stream=True)
    r.raise_for_status()
    size = 0
    with local_path.open("wb") as f:
        for chunk in r.iter_content(chunk_size=1024 * 256):
            if chunk:
                f.write(chunk)
                size += len(chunk)
    if size > MAX_FILE_MB * 1024 * 1024:
        print(f"    (large file {size // (1024*1024)} MB)")


def download_notebook(session: requests.Session, headers: dict, remote_path: str, local_path: Path) -> None:
    local_path.parent.mkdir(parents=True, exist_ok=True)
    r = session.get(
        f"{BASE_URL}/api/contents/{remote_path}?content=1&type=notebook",
        headers=headers,
        timeout=120,
    )
    r.raise_for_status()
    nb = r.json().get("content")
    local_path.write_text(json.dumps(nb, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


def sync_tree(
    session: requests.Session,
    headers: dict,
    remote_path: str,
    local_path: Path,
    manifest: list[dict],
    stats: dict,
) -> None:
    rel = remote_path.replace(REMOTE_ROOT, "").lstrip("/") or "."
    print(f"  folder: {rel}")

    try:
        items = list_dir(session, headers, remote_path)
    except Exception as exc:
        print(f"    SKIP (list failed): {exc}")
        stats["errors"] += 1
        return

    for item in sorted(items, key=lambda x: (x.get("type") != "directory", x.get("name", "").lower())):
        name = item.get("name") or ""
        if name in SKIP_NAMES:
            continue

        child_remote = f"{remote_path}/{name}" if remote_path else name
        child_local = local_path / name
        itype = item.get("type")

        if itype == "directory":
            sync_tree(session, headers, child_remote, child_local, manifest, stats)
            continue

        if child_local.is_file():
            stats["skipped"] += 1
            continue

        try:
            size_mb = (item.get("size") or 0) / (1024 * 1024)
            if size_mb > MAX_FILE_MB:
                print(f"    skip huge: {name} ({size_mb:.0f} MB)")
                stats["skipped"] += 1
                continue

            print(f"    get: {name}")
            if itype == "notebook" or name.endswith(".ipynb"):
                download_notebook(session, headers, child_remote, child_local)
            else:
                download_file(session, headers, child_remote, child_local)

            stats["downloaded"] += 1
            manifest.append(
                {
                    "remote": child_remote,
                    "local": str(child_local.relative_to(LOCAL_ROOT)),
                    "type": itype,
                    "size": item.get("size"),
                }
            )
        except Exception as exc:
            print(f"    FAIL {name}: {exc}")
            stats["errors"] += 1


def main() -> int:
    print(f"Jupyter → {LOCAL_ROOT}")
    print("Using your Chrome session (same as opening the site in browser)…\n")

    session, headers = chrome_session()
    LOCAL_ROOT.mkdir(parents=True, exist_ok=True)

    manifest: list[dict] = []
    stats = {"downloaded": 0, "skipped": 0, "errors": 0}
    started = datetime.now()

    print(f"Opening remote folder: {REMOTE_ROOT}")
    sync_tree(session, headers, REMOTE_ROOT, LOCAL_ROOT, manifest, stats)

    meta = {
        "synced_at": started.strftime("%Y-%m-%d %H:%M:%S"),
        "remote_root": REMOTE_ROOT,
        "jupyter_url": f"{BASE_URL}/tree/{REMOTE_ROOT}",
        "local_root": str(LOCAL_ROOT),
        "downloaded": stats["downloaded"],
        "skipped": stats["skipped"],
        "errors": stats["errors"],
        "files": manifest,
    }
    (LOCAL_ROOT / "_SYNC_MANIFEST.json").write_text(
        json.dumps(meta, indent=2, ensure_ascii=False),
        encoding="utf-8",
    )

    print(f"\nDone.")
    print(f"  downloaded: {stats['downloaded']}")
    print(f"  skipped:    {stats['skipped']}")
    print(f"  errors:     {stats['errors']}")
    print(f"  saved to:   {LOCAL_ROOT}")
    return 0 if stats["errors"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
