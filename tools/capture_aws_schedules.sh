#!/bin/bash
# Step 1: list all schedules (wait, no search)
# Step 2: fetch SQL for each

cd "$(dirname "$0")"
echo ""
echo "Pipeline:"
echo "  1. Scheduled queries (193+) → wait + scroll → save all links"
echo "  2. Open each → Query statement → save SQL"
echo ""
python3 sync_aws_all_schedules.py "$@"
