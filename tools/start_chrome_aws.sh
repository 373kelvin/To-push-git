#!/bin/bash
# Attach SQL fetch to YOUR Chrome (keeps SSO). Quit Chrome first, then run this once.

PORT="${CHROME_CDP_PORT:-9222}"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

echo ""
echo "Starting Chrome with remote debugging on port $PORT"
echo "  → Log into AWS SSO in this window"
echo "  → Open cluster Schedules page"
echo "  → In another terminal:"
echo "       cd tools && python3 sync_aws_scheduled_sql.py --cdp --limit 3"
echo ""
echo "Keep this Chrome window open while the script runs."
echo ""

exec "$CHROME" --remote-debugging-port="$PORT" "$@"
