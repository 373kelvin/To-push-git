#!/bin/bash
# Open AWS Redshift cluster Schedules tab (analytics-prod-bi).
#
# Usage:
#   ./open_aws_redshift.sh              → cluster schedules (193+ queries load here)
#   ./open_aws_redshift.sh wait         → same + capture instructions
#   ./open_aws_redshift.sh job NAME     → one scheduled query detail
#   ./open_aws_redshift.sh links        → local console_links.txt

REGION="${AWS_REGION:-ap-south-1}"
CLUSTER="${REDSHIFT_CLUSTER:-analytics-prod-bi}"
BASE="https://${REGION}.console.aws.amazon.com/redshiftv2/home?region=${REGION}"
SCHEDULES_URL="${BASE}#/cluster-details?cluster=${CLUSTER}&tab=schedules"
LINKS_FILE="$(cd "$(dirname "$0")/.." && pwd)/aws/console_links.txt"
TOOLS_DIR="$(cd "$(dirname "$0")" && pwd)"

chrome_same_tab() {
  osascript <<APPLESCRIPT
tell application "Google Chrome"
  if (count of windows) = 0 then
    make new window
  end if
  set URL of active tab of front window to "$1"
  activate
end tell
APPLESCRIPT
}

MODE="${1:-scheduled}"
JOB="${2:-}"

pick_url() {
  case "$MODE" in
    list|scheduled|schedules|wait)
      echo "$SCHEDULES_URL"
      ;;
    job|schedule)
      if [ -z "$JOB" ]; then
        echo "Usage: $0 job QS-analytics-prod-bi-ob_data_prep_temp_with_workflow_lk1" >&2
        exit 1
      fi
      echo "${BASE}#/schedule-query-details?schedule=${JOB}"
      ;;
    links)
      if [ -f "$LINKS_FILE" ]; then
        open -a "Google Chrome" "file://${LINKS_FILE}"
        echo "Opened local link list: $LINKS_FILE"
        exit 0
      fi
      echo "No $LINKS_FILE — run: python3 sync_aws_scheduled.py" >&2
      exit 1
      ;;
    *)
      echo "Unknown mode: $MODE (use scheduled, wait, job, links)" >&2
      exit 1
      ;;
  esac
}

URL=$(pick_url)

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  AWS Redshift — cluster Schedules (analytics-prod-bi)        ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
echo "Region:  $REGION"
echo "Cluster: $CLUSTER"
echo "URL:     $URL"
echo ""
echo "What you should see in Chrome:"
echo "  • Cluster page → Schedules tab (already selected)"
echo "  • Section: Scheduled queries (193+) Info"
echo "  • Placeholder first → then all queries load"
echo "  • Scroll down until every row is visible"
echo ""
echo "SSO: log in in Chrome if prompted."
echo ""
echo "Opening in SAME Chrome tab (not a new tab) …"
chrome_same_tab "$URL" || open -a "Google Chrome" "$URL"
echo ""
echo "When ALL scheduled queries have loaded, run:"
echo "  cd \"$TOOLS_DIR\" && ./capture_aws_schedules.sh"
echo ""
