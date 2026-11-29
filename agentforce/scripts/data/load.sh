#!/usr/bin/env bash
# Load (or re-load) the refund-agent eval data into an org: spec/seeds + every task fixture.
# Idempotent: every object is upserted by its external id. Re-running also restores seed values,
# e.g. case statuses. Use reset.sh to also remove what the agent created during testing.
#
# Usage: agentforce/scripts/data/load.sh [org-alias]   (default: codelive-demo)
set -euo pipefail
ORG="${1:-codelive-demo}"
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../.." && pwd)"

cd "$REPO"
uv run --project open-stack python agentforce/scripts/data/build_csv.py

upsert() {  # sobject external-id-field
  sf data upsert bulk --sobject "$1" --file "$HERE/csv/$1.csv" --external-id "$2" \
    --target-org "$ORG" --wait 10 --line-ending LF --json 2>/dev/null \
  | python3 -c "import json,sys; d=json.load(sys.stdin); j=(d.get('result') or {}).get('jobInfo', {}); \
print(f\"$1: {j.get('numberRecordsProcessed', '?')} processed, {j.get('numberRecordsFailed', '?')} failed {d.get('message', '')}\")"
}

# Parents before children.
upsert Contact Store_Customer_Id__c
# Contacts without an Account are private to their owner; link them so the agent user can see them.
sf apex run --file "$HERE/../apex/link_store_contacts.apex" --target-org "$ORG" | grep -E "LINKED|Error|error" || true
upsert Store_Order__c External_Id__c
upsert Store_Order_Item__c External_Id__c
upsert Store_Return__c External_Id__c
upsert Store_Refund__c External_Id__c
upsert Case Store_Case_Id__c
echo "Done."
