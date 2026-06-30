#!/bin/bash
# Open a link in Chrome the normal way (macOS). Usage: ./open_in_chrome.sh [url]

URL="${1:-https://jupyter-analytics.paytmmoney.com/tree}"

echo "Checking $URL ..."
HTTP=$(curl -sI -m 8 -o /dev/null -w "%{http_code}" -L "$URL" 2>/dev/null || echo "000")

case "$HTTP" in
  200) STATUS="up — page loaded" ;;
  302|301) STATUS="up — redirects (probably SSO, that's fine)" ;;
  401|403) STATUS="reachable but you may need to log in" ;;
  000) STATUS="can't reach from here (try VPN?)" ;;
  *) STATUS="HTTP $HTTP" ;;
esac

echo "Site: $STATUS"
echo "Opening Chrome ..."
open -a "Google Chrome" "$URL"
echo "Done. Look at your Chrome window."
