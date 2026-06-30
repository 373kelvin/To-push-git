# Dashboard & tools

## Run dashboard (quick)

```bash
cd "/Users/prathamsumitchowdhury/Desktop/DATA_IQ_PULSE/pratham-data-hub/tools"
python3 dashboard_server.py
```

Then open **http://127.0.0.1:8777** in Chrome.

---

## Requirements

- Python 3
- Install once: `pip3 install -r requirements.txt`

---

## Main commands

| Command | Purpose |
|---------|---------|
| `python3 dashboard_server.py` | Start web UI |
| `./start_dashboard.sh` | Same as above |
| `python3 sync_queries.py` | Sync Redash → `../redash/` |
| `python3 sync_jupyter_pratham.py` | Sync Jupyter → `../jupyter/` |
| `python3 sync_aws_scheduled.py` | Sync AWS → `../aws/` |
| `./open_aws_redshift.sh` | Open AWS scheduled queries in Chrome |
| `./open_in_chrome.sh` | Open company Jupyter in Chrome |
| `python3 build_index.py` | Index Jupyter for search |
| `python3 search_queries.py "term"` | CLI search Redash |
| `python3 search_scripts.py "term"` | CLI search Jupyter |

---

## Troubleshooting

| Problem | Fix |
|---------|-----|
| Blank / “Run the server first” | Use `python3 dashboard_server.py`, not the HTML file |
| “No catalog” | Run `python3 sync_queries.py` first |
| Jupyter tab empty | Run `python3 build_index.py` |
| Port busy | Server picks next free port — read the URL in terminal |

Full docs: [../README.md](../README.md)
