#!/usr/bin/env python3
"""Local Redash-style query browser — http://127.0.0.1:8777"""

from __future__ import annotations

import json
import mimetypes
import os
import socket
import sys
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

from paths import AWS, AWS_CATALOG, AWS_LINKS, AWS_SQL, DASHBOARD_DIR, HUB, JUPYTER, JUPYTER_CATALOG, REDASH, REDASH_CATALOG, TOOLS
from aws_catalog import aws_file_path, build_aws_catalog
from aws_console_urls import AWS_REGION, NAV_STEPS_SHORT, query_editor_url, schedule_list_url

ROOT = TOOLS
CATALOG_PATH = REDASH_CATALOG / "index.json"
SIMILARITY_PATH = REDASH_CATALOG / "similarity.json"
JUPYTER_ROOT = JUPYTER
JUPYTER_INDEX = JUPYTER_CATALOG / "index.json"
JUPYTER_TREE = JUPYTER_CATALOG / "folder_tree.json"
AWS_CATALOG_PATH = AWS_CATALOG
DASHBOARD_DIR = DASHBOARD_DIR
AWS_LINKS_DIR = AWS_LINKS
REDASH_ROOT = REDASH
DEFAULT_PORT = 8777

_meta: dict | None = None
_queries: list[dict] = []
_search_text: dict[int, str] = {}
_aws_basenames: set[str] = set()
_aws_catalog: dict | None = None
_similarity: dict | None = None
_jupyter: dict | None = None
_jupyter_entries: list[dict] = []
_jupyter_tree: dict | None = None


def find_free_port(start: int = DEFAULT_PORT, tries: int = 10) -> int:
    for port in range(start, start + tries):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            try:
                s.bind(("127.0.0.1", port))
                return port
            except OSError:
                continue
    raise RuntimeError(f"No free port in range {start}-{start + tries - 1}")


def load_catalog() -> None:
    global _meta, _queries, _search_text, _aws_basenames
    if _meta is not None:
        return
    if not CATALOG_PATH.is_file():
        raise FileNotFoundError(
            f"Missing {CATALOG_PATH.name}. From this folder run: python3 sync_queries.py"
        )
    print("Loading catalog…", flush=True)
    raw = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
    _meta = {
        "synced_at": raw.get("synced_at"),
        "redash_url": raw.get("redash_url"),
        "total_queries": raw.get("total_queries", 0),
        "by_date": raw.get("by_date") or {},
        "by_category": raw.get("by_category") or {},
        "by_product": raw.get("by_product") or {},
        "scheduled_ids": raw.get("scheduled_ids") or [],
    }
    _queries = []
    _search_text = {}
    for e in raw.get("queries") or []:
        row = dict(e)
        st = row.pop("search_text", "") or ""
        _search_text[row["id"]] = st
        _queries.append(row)
    _aws_basenames = set()
    if AWS_LINKS_DIR.is_dir():
        for p in AWS_LINKS_DIR.iterdir():
            if p.name.endswith(".sql"):
                _aws_basenames.add(p.name)
    print(f"  Loaded {_meta['total_queries']} queries", flush=True)


def score_query(q: str, entry: dict) -> int:
    q = q.lower().strip()
    if not q:
        return 1
    name = (entry.get("name") or "").lower()
    text = _search_text.get(entry["id"], "").lower()
    s = 0
    if q in name:
        s += 100
    if name.startswith(q):
        s += 50
    for tag in entry.get("tags") or []:
        if q in tag.lower():
            s += 40
    for cat in entry.get("categories") or []:
        if q in cat.lower():
            s += 30
    if q in text:
        s += 20 + text.count(q)
    return s


def is_aws_entry(entry: dict) -> bool:
    return Path(entry.get("file", "")).name in _aws_basenames


def read_sql(entry: dict) -> str:
    path = REDASH_ROOT / entry["file"]
    if not path.is_file():
        return "-- file not found"
    return path.read_text(encoding="utf-8")


def slim_entry(entry: dict) -> dict:
    return {
        "id": entry["id"],
        "name": entry["name"],
        "file": entry["file"],
        "updated_at": entry.get("updated_at"),
        "created_at": entry.get("created_at"),
        "tags": entry.get("tags") or [],
        "categories": entry.get("categories") or [],
        "products": entry.get("products") or [],
        "description": entry.get("description"),
        "is_major": entry.get("is_major", False),
        "is_draft": entry.get("is_draft", False),
        "is_favorite": entry.get("is_favorite", False),
        "schedule": entry.get("schedule"),
        "runtime": entry.get("runtime"),
        "sql_lines": entry.get("sql_lines"),
        "recent_access_rank": entry.get("recent_access_rank"),
        "importance_tier": entry.get("importance_tier"),
        "importance_label": entry.get("importance_label"),
        "importance_raw": entry.get("importance_raw"),
        "importance_pct": entry.get("importance_pct"),
        "name_cluster_size": entry.get("name_cluster_size"),
        "is_major": entry.get("is_major", False),
        "is_aws": is_aws_entry(entry),
    }


def filter_queries(params: dict) -> list[dict]:
    load_catalog()
    entries = list(_queries)

    q = (params.get("q") or [""])[0].strip()
    category = (params.get("category") or [""])[0]
    product = (params.get("product") or [""])[0]
    date = (params.get("date") or [""])[0]
    from_date = (params.get("from") or [""])[0]
    to_date = (params.get("to") or [""])[0]
    major = (params.get("major") or [""])[0] in ("1", "true", "yes")
    tier = (params.get("tier") or [""])[0].upper()
    aws_only = (params.get("aws") or [""])[0] in ("1", "true", "yes")
    sort = (params.get("sort") or ["updated"])[0]
    try:
        limit = min(int((params.get("limit") or ["100"])[0]), 500)
    except ValueError:
        limit = 100

    if category:
        ids = set(_meta.get("by_category", {}).get(category, []))
        entries = [e for e in entries if e["id"] in ids]
    if product:
        entries = [e for e in entries if product in (e.get("products") or [])]
    if date:
        ids = set(_meta.get("by_date", {}).get(date, []))
        entries = [e for e in entries if e["id"] in ids]
    if from_date:
        entries = [e for e in entries if (e.get("updated_at") or "")[:10] >= from_date]
    if to_date:
        entries = [e for e in entries if (e.get("updated_at") or "")[:10] <= to_date]
    if major:
        entries = [e for e in entries if e.get("importance_tier") in ("P1", "P2")]
    if tier in ("P1", "P2", "P3", "P4"):
        entries = [e for e in entries if e.get("importance_tier") == tier]
    if aws_only:
        entries = [e for e in entries if is_aws_entry(e)]

    if q:
        scored = [(score_query(q, e), e) for e in entries]
        scored = [(s, e) for s, e in scored if s > 0]
        scored.sort(key=lambda x: (-x[0], x[1].get("updated_at") or ""))
        entries = [e for _, e in scored]
    elif sort == "name":
        entries.sort(key=lambda e: (e.get("name") or "").lower())
    elif sort == "id":
        entries.sort(key=lambda e: e["id"], reverse=True)
    elif sort == "recent":
        entries.sort(
            key=lambda e: (e.get("recent_access_rank") is None, e.get("recent_access_rank") or 9999)
        )
    else:
        entries.sort(key=lambda e: e.get("updated_at") or "", reverse=True)

    return [slim_entry(e) for e in entries[:limit]]


def load_aws_catalog() -> dict:
    global _aws_catalog
    if _aws_catalog is not None:
        return _aws_catalog
    _aws_catalog = build_aws_catalog(write=False)
    return _aws_catalog


def load_similarity() -> dict:
    global _similarity
    if _similarity is not None:
        return _similarity
    if not SIMILARITY_PATH.is_file():
        _similarity = {"edges": [], "edge_count": 0}
        return _similarity
    _similarity = json.loads(SIMILARITY_PATH.read_text(encoding="utf-8"))
    return _similarity


def filter_aws_jobs(params: dict) -> list[dict]:
    cat = load_aws_catalog()
    jobs = list(cat.get("jobs") or [])
    status = (params.get("status") or [""])[0]
    q = (params.get("q") or [""])[0].strip().lower()
    if status in ("enabled", "disabled"):
        jobs = [j for j in jobs if j.get("status") == status]
    if q:
        jobs = [
            j
            for j in jobs
            if q in (j.get("name") or "").lower() or q in (j.get("console_url") or "").lower()
        ]
    slim = []
    for j in jobs:
        slim.append(
            {
                "id": j["id"],
                "name": j["name"],
                "status": j.get("status"),
                "last_status": j.get("last_status"),
                "updated_at": j.get("updated_at"),
                "last_run": j.get("last_run"),
                "console_url": j.get("console_url"),
                "file": j.get("file"),
                "sql_available": j.get("sql_available"),
            }
        )
    return slim


def filter_similarity(params: dict) -> list[dict]:
    sim = load_similarity()
    edges = list(sim.get("edges") or [])
    try:
        min_pct = float((params.get("min_pct") or ["50"])[0])
    except ValueError:
        min_pct = 50.0
    q = (params.get("q") or [""])[0].strip().lower()
    edges = [e for e in edges if e.get("similarity_pct", 0) >= min_pct]
    if q:
        edges = [
            e for e in edges
            if q in (e.get("redash_name") or "").lower() or q in (e.get("aws_name") or "").lower()
        ]
    edges.sort(key=lambda e: -e.get("similarity_pct", 0))
    return edges[:200]


def load_jupyter() -> dict:
    global _jupyter, _jupyter_entries, _jupyter_tree
    if _jupyter is not None:
        return _jupyter
    if not JUPYTER_INDEX.is_file():
        _jupyter = {"entries": [], "total": 0, "by_folder": {}, "by_kind": {}}
        _jupyter_entries = []
        _jupyter_tree = {"name": "PRATHAM", "path": "", "type": "folder", "folders": [], "files": []}
        return _jupyter
    _jupyter = json.loads(JUPYTER_INDEX.read_text(encoding="utf-8"))
    _jupyter_entries = list(_jupyter.get("entries") or [])
    if JUPYTER_TREE.is_file():
        _jupyter_tree = json.loads(JUPYTER_TREE.read_text(encoding="utf-8"))
    else:
        _jupyter_tree = {"name": "PRATHAM", "path": "", "type": "folder", "folders": [], "files": []}
    return _jupyter


def score_jupyter(q: str, e: dict) -> int:
    q = q.lower().strip()
    if not q:
        return 1
    s = 0
    if q in (e.get("name") or "").lower():
        s += 100
    if q in (e.get("local") or "").lower():
        s += 60
    if q in (e.get("folder") or "").lower():
        s += 50
    if q in (e.get("search_text") or ""):
        s += 10 + (e.get("search_text") or "").count(q)
    return s


def jupyter_type_tag(entry: dict) -> str:
    name = (entry.get("name") or "").lower()
    if name.endswith(".ipynb"):
        return "notebook"
    if name.endswith(".py"):
        return "py"
    if name.endswith(".csv"):
        return "csv"
    if name.endswith(".xlsx") or name.endswith(".xls"):
        return "xlsx"
    return "other"


def filter_jupyter_files(params: dict) -> list[dict]:
    load_jupyter()
    items = list(_jupyter_entries)
    q = (params.get("q") or [""])[0].strip()
    folder = (params.get("folder") or [""])[0]
    path_prefix = (params.get("path") or [""])[0].strip().strip("/")
    kind = (params.get("kind") or [""])[0]
    types_raw = (params.get("types") or [""])[0].strip()
    allowed_types = {t.strip() for t in types_raw.split(",") if t.strip()} if types_raw else set()
    try:
        limit = min(int((params.get("limit") or ["200"])[0]), 500)
    except ValueError:
        limit = 200

    if folder:
        items = [e for e in items if e.get("folder") == folder]
    if path_prefix:
        prefix = path_prefix + "/"
        items = [
            e
            for e in items
            if e.get("local") == path_prefix.rstrip("/")
            or (e.get("local") or "").startswith(prefix)
        ]
    if kind:
        items = [e for e in items if e.get("kind") == kind]
    if allowed_types:
        items = [e for e in items if jupyter_type_tag(e) in allowed_types]
    if q:
        scored = [(score_jupyter(q, e), e) for e in items]
        scored = [(s, e) for s, e in scored if s > 0]
        scored.sort(key=lambda x: (-x[0], x[1].get("name", "")))
        items = [e for _, e in scored]
    else:
        items.sort(key=lambda e: (e.get("local") or ""))

    slim = []
    for e in items[:limit]:
        slim.append(
            {
                "id": e["id"],
                "name": e["name"],
                "local": e["local"],
                "folder": e.get("folder"),
                "kind": e.get("kind"),
                "file_type": jupyter_type_tag(e),
                "modified_at": e.get("modified_at"),
                "jupyter_open": e.get("jupyter_open"),
                "jupyter_tree": e.get("jupyter_tree"),
            }
        )
    return slim


def read_jupyter_file(rel: str) -> str:
    path = (JUPYTER_ROOT / rel).resolve()
    root = JUPYTER_ROOT.resolve()
    if not str(path).startswith(str(root)) or not path.is_file():
        return ""
    if path.suffix == ".ipynb":
        try:
            nb = json.loads(path.read_text(encoding="utf-8"))
            chunks = []
            for i, cell in enumerate(nb.get("cells") or [], 1):
                src = cell.get("source") or []
                body = "".join(src) if isinstance(src, list) else str(src)
                chunks.append(f"# --- cell {i} ({cell.get('cell_type')}) ---\n{body}")
            return "\n\n".join(chunks)
        except Exception:
            pass
    try:
        return path.read_text(encoding="utf-8", errors="replace")[:500_000]
    except Exception:
        return "(binary or unreadable file)"


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt: str, *args) -> None:
        if args and str(args[0]).startswith("/api/"):
            return
        super().log_message(fmt, *args)

    def _send_json(self, data: object, status: int = 200) -> None:
        body = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _send_file(self, path: Path) -> None:
        if not path.is_file():
            self.send_error(404)
            return
        content = path.read_bytes()
        ctype = mimetypes.guess_type(str(path))[0] or "application/octet-stream"
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        path = parsed.path
        params = parse_qs(parsed.query)

        try:
            if path == "/favicon.ico":
                self.send_response(204)
                self.end_headers()
                return
            if path in ("/", "/index.html"):
                return self._send_file(DASHBOARD_DIR / "index.html")
            if path == "/api/health":
                return self._send_json({"ok": True, "root": str(HUB), "tools": str(TOOLS)})
            if path == "/api/meta":
                load_catalog()
                by_cat = _meta.get("by_category") or {}
                by_prod = _meta.get("by_product") or {}
                by_date = _meta.get("by_date") or {}
                return self._send_json(
                    {
                        "synced_at": _meta.get("synced_at"),
                        "redash_url": _meta.get("redash_url"),
                        "total": _meta.get("total_queries", 0),
                        "categories": [
                            {"name": k, "count": len(v)}
                            for k, v in sorted(by_cat.items(), key=lambda x: -len(x[1]))
                        ],
                        "products": [
                            {"name": k, "count": len(v)}
                            for k, v in sorted(by_prod.items(), key=lambda x: -len(x[1]))
                        ],
                        "dates": [
                            {"date": d, "count": len(ids)}
                            for d, ids in list(by_date.items())[:120]
                        ],
                        "major_count": sum(1 for e in _queries if e.get("importance_tier") in ("P1", "P2")),
                        "tier_counts": {
                            t: sum(1 for e in _queries if e.get("importance_tier") == t)
                            for t in ("P1", "P2", "P3", "P4")
                        },
                        "aws_count": sum(1 for e in _queries if is_aws_entry(e)),
                        "aws_scheduled": load_aws_catalog().get("total", 0),
                        "similarity_count": load_similarity().get("edge_count", 0),
                        "jupyter_count": load_jupyter().get("total", 0),
                    }
                )
            if path == "/api/jupyter/meta":
                cat = load_jupyter()
                return self._send_json(
                    {
                        "built_at": cat.get("built_at"),
                        "synced_at": cat.get("synced_at"),
                        "jupyter_url": cat.get("jupyter_url"),
                        "local_root": cat.get("local_root"),
                        "total": cat.get("total", 0),
                        "by_folder": cat.get("by_folder") or {},
                        "by_kind": cat.get("by_kind") or {},
                        "ai_map": str(JUPYTER_ROOT / "catalog" / "AI_NAVIGATION.txt"),
                    }
                )
            if path == "/api/jupyter/tree":
                load_jupyter()
                return self._send_json(_jupyter_tree or {})
            if path == "/api/jupyter/files":
                results = filter_jupyter_files(params)
                return self._send_json({"count": len(results), "results": results})
            if path.startswith("/api/jupyter/file/"):
                load_jupyter()
                fid = path.rsplit("/", 1)[-1]
                entry = next((e for e in _jupyter_entries if e["id"] == fid), None)
                if not entry:
                    return self._send_json({"error": "not found"}, 404)
                return self._send_json(
                    {
                        **entry,
                        "content": read_jupyter_file(entry["local"]),
                        "local_path": str(JUPYTER_ROOT / entry["local"]),
                    }
                )
            if path == "/api/aws/meta":
                cat = load_aws_catalog()
                return self._send_json(
                    {
                        "synced_at": cat.get("synced_at"),
                        "total": cat.get("total", 0),
                        "enabled_count": cat.get("enabled_count", 0),
                        "disabled_count": cat.get("disabled_count", 0),
                        "sql_count": cat.get("sql_count", 0),
                        "aws_region": cat.get("aws_region") or AWS_REGION,
                        "aws_console_list": schedule_list_url(AWS_REGION),
                        "aws_console_editor": query_editor_url(AWS_REGION),
                        "aws_console_nav": NAV_STEPS_SHORT,
                        "console_links_file": str(AWS / "console_links.txt"),
                        "note": cat.get("note"),
                    }
                )
            if path == "/api/aws/jobs":
                jobs = filter_aws_jobs(params)
                return self._send_json({"count": len(jobs), "results": jobs})
            if path.startswith("/api/aws/job/"):
                job_id = path.rsplit("/", 1)[-1]
                cat = load_aws_catalog()
                job = next((j for j in cat.get("jobs") or [] if j["id"] == job_id), None)
                if not job:
                    return self._send_json({"error": "not found"}, 404)
                path_file = aws_file_path(job)
                sql = path_file.read_text(encoding="utf-8") if path_file.is_file() else ""
                return self._send_json({**job, "sql": sql, "console_url": job.get("console_url")})
            if path == "/api/similarity":
                edges = filter_similarity(params)
                return self._send_json({"count": len(edges), "results": edges})
            if path == "/api/queries":
                results = filter_queries(params)
                return self._send_json({"count": len(results), "results": results})
            if path.startswith("/api/query/"):
                load_catalog()
                qid = int(path.rsplit("/", 1)[-1])
                entry = next((e for e in _queries if e["id"] == qid), None)
                if not entry:
                    return self._send_json({"error": "not found"}, 404)
                redash = (_meta.get("redash_url") or "").rstrip("/")
                return self._send_json(
                    {
                        **slim_entry(entry),
                        "sql": read_sql(entry),
                        "redash_link": f"{redash}/queries/{qid}" if redash else None,
                    }
                )
            self.send_error(404)
        except FileNotFoundError as exc:
            self._send_json({"error": str(exc)}, 500)
        except Exception as exc:
            self._send_json({"error": str(exc)}, 500)


def main() -> int:
    os.chdir(TOOLS)

    if not CATALOG_PATH.is_file():
        print("ERROR: redash/catalog/index.json not found.", file=sys.stderr)
        print(f"  cd \"{TOOLS}\"", file=sys.stderr)
        print("  python3 sync_queries.py", file=sys.stderr)
        return 1

    try:
        load_catalog()
        port = find_free_port(DEFAULT_PORT)
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    url = f"http://127.0.0.1:{port}"
    print(f"\nPRATHAM DATA dashboard running at:\n  {url}\n")
    print(f"Hub: {HUB}")
    print("Keep this terminal open. Press Ctrl+C to stop.")
    print("Run from tools/: python3 dashboard_server.py\n")
    try:
        webbrowser.open(url)
    except Exception:
        pass
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
