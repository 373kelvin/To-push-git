#!/usr/bin/env python3
"""Build searchable catalog + folder symlinks for local Jupyter exports."""

from __future__ import annotations

import json
import re
import sys
from datetime import datetime
from pathlib import Path
from urllib.parse import quote

from paths import HUB, JUPYTER, TOOLS

ROOT = JUPYTER
CATALOG_DIR = JUPYTER / "catalog"
INDEX_PATH = CATALOG_DIR / "index.json"
TREE_PATH = CATALOG_DIR / "folder_tree.json"
AI_MAP_PATH = CATALOG_DIR / "AI_NAVIGATION.txt"
BY_FOLDER = JUPYTER / "by_folder"
SKIP_FILES = {"build_index.py", "search_scripts.py", "dashboard_server.py", "sync_jupyter_pratham.py", "paths.py"}
MANIFEST = ROOT / "_SYNC_MANIFEST.json"
JUPYTER_BASE = "https://jupyter-analytics.paytmmoney.com"
REMOTE_ROOT = "PRATHAM"
SKIP_DIRS = {".ipynb_checkpoints", "__pycache__", "catalog", "by_folder", "dashboard"}
TEXT_EXTS = {".py", ".sql", ".md", ".txt", ".yaml", ".yml", ".json", ".sh", ".log", ".csv"}
MAX_INDEX_BYTES = 120_000


def ext_kind(path: Path) -> str:
    if path.suffix == ".ipynb":
        return "notebook"
    if path.suffix == ".py":
        return "python"
    if path.suffix in (".csv", ".xlsx", ".xlsx", ".parquet"):
        return "data"
    if path.suffix in (".png", ".jpg", ".jpeg", ".gif"):
        return "image"
    return "file"


def jupyter_urls(rel: str, kind: str) -> dict:
    remote = f"{REMOTE_ROOT}/{rel}".replace("\\", "/")
    enc = quote(remote, safe="/")
    parent = "/".join(remote.split("/")[:-1])
    return {
        "jupyter_tree": f"{JUPYTER_BASE}/tree/{quote(parent, safe='/')}" if parent else f"{JUPYTER_BASE}/tree/{REMOTE_ROOT}",
        "jupyter_open": f"{JUPYTER_BASE}/notebooks/{enc}" if kind == "notebook" else f"{JUPYTER_BASE}/tree/{quote(parent, safe='/')}",
    }


def read_search_snippet(path: Path) -> str:
    try:
        if path.suffix == ".ipynb":
            data = json.loads(path.read_text(encoding="utf-8"))
            parts: list[str] = []
            for cell in data.get("cells") or []:
                src = cell.get("source") or []
                if isinstance(src, list):
                    parts.append("".join(src))
                else:
                    parts.append(str(src))
            text = "\n".join(parts)
        elif path.suffix.lower() in TEXT_EXTS or path.stat().st_size < 500_000:
            text = path.read_text(encoding="utf-8", errors="ignore")
        else:
            return ""
        text = re.sub(r"\s+", " ", text).strip()
        return text[:MAX_INDEX_BYTES]
    except Exception:
        return ""


def top_folder(rel: Path) -> str:
    parts = rel.parts
    return parts[0] if parts else "(root)"


def clear_symlinks(base: Path) -> None:
    if not base.is_dir():
        return
    for p in base.iterdir():
        if p.is_symlink():
            p.unlink()
        elif p.is_dir():
            clear_symlinks(p)
            try:
                p.rmdir()
            except OSError:
                pass


def symlink_views(entries: list[dict]) -> None:
    BY_FOLDER.mkdir(parents=True, exist_ok=True)
    clear_symlinks(BY_FOLDER)
    by_top: dict[str, list[dict]] = {}
    for e in entries:
        by_top.setdefault(e["folder"], []).append(e)

    index_lines = ["# PRATHAM Jupyter scripts — by top folder", ""]
    for folder in sorted(by_top):
        dest_dir = BY_FOLDER / folder.replace("/", "_")
        dest_dir.mkdir(parents=True, exist_ok=True)
        index_lines.append(f"## {folder} ({len(by_top[folder])} files)")
        for e in sorted(by_top[folder], key=lambda x: x["name"].lower()):
            src = ROOT / e["local"]
            if not src.is_file():
                continue
            link = dest_dir / e["name"]
            if link.exists():
                link = dest_dir / f"{e['id']}__{e['name']}"
            try:
                link.symlink_to(src.resolve())
            except OSError:
                pass
            index_lines.append(f"  {e['kind']:8}  {e['local']}")
        index_lines.append("")

    (BY_FOLDER / "_INDEX.txt").write_text("\n".join(index_lines) + "\n", encoding="utf-8")


def scan_files() -> list[dict]:
    remote_map: dict[str, str] = {}
    if MANIFEST.is_file():
        meta = json.loads(MANIFEST.read_text(encoding="utf-8"))
        for f in meta.get("files") or []:
            remote_map[f.get("local", "")] = f.get("remote", "")

    entries: list[dict] = []
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(ROOT)
        if any(part in SKIP_DIRS for part in rel.parts):
            continue
        if rel.name.startswith("_") and rel.suffix == ".json":
            continue
        if rel.parts[0] in ("dashboard",):
            continue
        if rel.name in SKIP_FILES:
            continue

        rel_s = rel.as_posix()
        path_parts = list(rel.parts[:-1])
        kind = ext_kind(path)
        stat = path.stat()
        mtime = datetime.fromtimestamp(stat.st_mtime).strftime("%Y-%m-%d %H:%M:%S")
        snippet = read_search_snippet(path) if kind in ("notebook", "python", "file") else ""
        name = path.name
        folder = top_folder(rel)
        fid = re.sub(r"[^\w.-]+", "-", rel_s.lower())[:120]

        search_bits = [name, rel_s, folder, kind, snippet]
        entry = {
            "id": fid,
            "name": name,
            "local": rel_s,
            "folder": folder,
            "path_parts": path_parts,
            "kind": kind,
            "size": stat.st_size,
            "modified_at": mtime,
            "remote": remote_map.get(rel_s, f"{REMOTE_ROOT}/{rel_s}"),
            **jupyter_urls(rel_s, kind),
            "search_text": " ".join(search_bits).lower(),
        }
        entries.append(entry)
    return entries


def build_folder_tree(entries: list[dict]) -> dict:
    """Nested folder tree mirroring Jupyter layout (for UI + AI navigation)."""

    def node(path: str, name: str) -> dict:
        return {"name": name, "path": path, "type": "folder", "folders": [], "files": []}

    root = node("", "PRATHAM")
    index: dict[str, dict] = {"": root}

    for e in entries:
        parts = e["local"].split("/")
        *dirs, fname = parts
        parent = root
        path_acc: list[str] = []
        for d in dirs:
            path_acc.append(d)
            p = "/".join(path_acc)
            if p not in index:
                folder = node(p, d)
                parent["folders"].append(folder)
                index[p] = folder
            parent = index[p]
        parent["files"].append(
            {
                "id": e["id"],
                "name": fname,
                "kind": e["kind"],
                "local": e["local"],
                "modified_at": e.get("modified_at"),
            }
        )

    def sort_tree(n: dict) -> None:
        n["folders"].sort(key=lambda x: x["name"].lower())
        n["files"].sort(key=lambda x: x["name"].lower())
        for f in n["folders"]:
            sort_tree(f)

    sort_tree(root)
    return root


def write_ai_map(entries: list[dict], tree: dict, by_folder: dict[str, int]) -> None:
    lines = [
        "PRATHAM JUPYTER SCRIPTS — AI navigation map",
        "=" * 50,
        f"Local root : {ROOT}",
        f"Remote root: {JUPYTER_BASE}/tree/{REMOTE_ROOT}",
        f"Built      : {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
        f"Total files: {len(entries)}",
        "",
        "How to navigate (same folder names as Jupyter):",
        "  1. Dashboard → tab 'Jupyter Scripts' → Folders view",
        "  2. CLI search: python3 search_scripts.py \"keyword\"",
        "  3. Read file : PRATHAM JUPYTER SCRIPTS/<local path from tree below>",
        "",
        "Top-level folders:",
    ]
    for folder, count in sorted(by_folder.items(), key=lambda x: (-x[1], x[0])):
        lines.append(f"  {folder}/  ({count} files)")

    def walk(n: dict, depth: int = 0) -> None:
        indent = "  " * depth
        if n["path"]:
            fc = len(n.get("files") or [])
            dc = len(n.get("folders") or [])
            lines.append(f"{indent}{n['name']}/  [{fc} files, {dc} subfolders]")
            for f in n.get("files") or []:
                if f["kind"] in ("notebook", "python"):
                    lines.append(f"{indent}  • {f['name']}  ({f['kind']}) → {f['local']}")
        for sub in n.get("folders") or []:
            walk(sub, depth + 1 if n["path"] else 0)

    lines.append("")
    lines.append("Full tree (notebooks + python highlighted):")
    walk(tree, 0)
    AI_MAP_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    print("Scanning PRATHAM JUPYTER SCRIPTS …")
    entries = scan_files()
    by_folder: dict[str, list[str]] = {}
    by_kind: dict[str, int] = {}
    for e in entries:
        by_folder.setdefault(e["folder"], []).append(e["id"])
        by_kind[e["kind"]] = by_kind.get(e["kind"], 0) + 1

    synced = ""
    if MANIFEST.is_file():
        synced = json.loads(MANIFEST.read_text()).get("synced_at", "")

    by_folder_counts = {k: len(v) for k, v in sorted(by_folder.items(), key=lambda x: -len(x[1]))}
    tree = build_folder_tree(entries)

    catalog = {
        "built_at": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "synced_at": synced,
        "jupyter_url": f"{JUPYTER_BASE}/tree/{REMOTE_ROOT}",
        "local_root": str(ROOT),
        "total": len(entries),
        "by_folder": by_folder_counts,
        "by_kind": by_kind,
        "entries": entries,
    }
    CATALOG_DIR.mkdir(parents=True, exist_ok=True)
    INDEX_PATH.write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")
    TREE_PATH.write_text(json.dumps(tree, indent=2, ensure_ascii=False), encoding="utf-8")

    print("Building by_folder/ symlinks …")
    symlink_views(entries)
    print("Writing AI navigation map …")
    write_ai_map(entries, tree, by_folder_counts)

    print(f"\nIndexed {len(entries)} files")
    print(f"  notebooks: {by_kind.get('notebook', 0)}")
    print(f"  python:    {by_kind.get('python', 0)}")
    print(f"  catalog:   {INDEX_PATH.relative_to(ROOT)}")
    print(f"  tree:      {TREE_PATH.relative_to(ROOT)}")
    print(f"  AI map:    {AI_MAP_PATH.relative_to(ROOT)}")
    print(f"  browse:    by_folder/_INDEX.txt")
    return 0


if __name__ == "__main__":
    sys.exit(main())
