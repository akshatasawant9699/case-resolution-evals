#!/usr/bin/env bash
# Put the org back to the seed state between test runs:
#   1. delete agent-issued refunds and all notes on store cases
#   2. re-upsert the seed + fixture data (restores case statuses and any edited rows)
#
# Usage: agentforce/scripts/data/reset.sh [org-alias]   (default: codelive-demo)
set -euo pipefail
ORG="${1:-codelive-demo}"
HERE="$(cd "$(dirname "$0")" && pwd)"

sf apex run --file "$HERE/../apex/reset_agent_changes.apex" --target-org "$ORG" | grep -E "RESET|Compiled|Executed|Error" || true
"$HERE/load.sh" "$ORG"
