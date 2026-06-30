# pratham-data-hub

Local hub for **Redash queries**, **Jupyter scripts**, and **AWS scheduled SQL** — with a search dashboard.

---

## Launch dashboard (Mac or Windows)

You need **Python 3** installed.

### Mac / Linux

```bash
cd tools
python3 dashboard_server.py
```

Or:

```bash
cd tools
./start_dashboard.sh
```

### Windows

Open **Command Prompt** or **PowerShell**:

```bat
cd tools
python dashboard_server.py
```

Or double-click **`tools\start_dashboard.bat`**.

If `python` is not found, try `py dashboard_server.py`.

### Open in browser

Go to: **http://127.0.0.1:8777**

Keep the terminal window open. Press **Ctrl+C** to stop.

Do **not** open `tools/dashboard/index.html` directly — it needs the local server.

---

## Dashboard tabs

| Tab | What you see |
|-----|----------------|
| **My Queries** | Redash SQL, search, P1–P4 tiers |
| **Jupyter Scripts** | Local PRATHAM folder tree + file filters |
| **AWS Scheduled** | Real SQL from `aws/sql/` + console links |
| **Similarity** | Redash queries similar to AWS schedules |

Press **`/`** to focus search.

---

## What's in the repo

```
pratham-data-hub/
├── redash/          Redash SQL + catalog
├── jupyter/         Notebooks/scripts (+ catalog index; large csv/xlsx not in git)
├── aws/
│   ├── sql/         Real AWS scheduled query SQL (~170 files)
│   ├── catalog.json Job list + status
│   └── schedule_list.json
└── tools/           Scripts + dashboard (run everything from here)
```

---

## First-time setup (optional — refresh data)

Credentials stay on your machine only (`~/.cursor/redash.env`, `~/.cursor/redshift.env`). See `tools/redash.env.example` and `tools/redshift.env.example`.

```bash
cd tools
python3 sync_queries.py        # pull Redash (needs API key)
python3 build_index.py         # Jupyter search index
python3 sync_aws_scheduled.py  # AWS job status from Redshift
python3 aws_catalog.py         # rebuild catalog from aws/sql/
python3 dashboard_server.py
```

---

## AWS SQL

Real SQL lives in **`aws/sql/`**. Dashboard reads from there.

To fetch more from AWS Console (needs Chrome SSO):

```bash
cd tools
python3 sync_aws_all_schedules.py --list-only
python3 sync_aws_all_schedules.py --fetch-sql --batch 1 --resume
python3 aws_catalog.py
```

---

## Clone on a new machine

```bash
git clone https://github.com/YOUR_USERNAME/pratham-data-hub.git
cd pratham-data-hub/tools
python3 dashboard_server.py
```

Then open **http://127.0.0.1:8777**
