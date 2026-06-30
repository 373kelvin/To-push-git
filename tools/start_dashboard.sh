#!/bin/bash
set -e
cd "$(dirname "$0")"

if [ ! -f "../redash/catalog/index.json" ]; then
  echo "ERROR: No catalog. Run: python3 sync_queries.py"
  exit 1
fi

echo "Starting PRATHAM DATA dashboard…"
python3 dashboard_server.py
