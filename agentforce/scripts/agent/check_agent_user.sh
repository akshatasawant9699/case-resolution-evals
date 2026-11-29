#!/usr/bin/env bash
# Read-only checks before wiring the Store_Case_Resolution service agent to an Einstein Agent User:
#   - active Einstein Agent users, and the Einstein Agent license count
#   - the Einstein Agent User profile and the AgentforceServiceAgentUser permission set
#   - org-wide sharing defaults for Contact and Case (the actions run "with sharing")
# Changes nothing in the org.
#
# Usage: agentforce/scripts/agent/check_agent_user.sh [org-alias]   (default: codelive-demo)
set -euo pipefail
ORG="${1:-codelive-demo}"

q() {  # label soql
  echo "== $1"
  sf data query --json --target-org "$ORG" --query "$2" \
  | python3 -c "import json,sys; d=json.load(sys.stdin); r=d.get('result') or {}; \
recs=r.get('records'); print(d.get('message') if recs is None else \
'\n'.join('  ' + ', '.join(f'{k}={v}' for k,v in x.items() if k!='attributes') for x in recs) or '  (none)')"
}

q "Active Einstein Agent users" \
  "SELECT Username, Name, Profile.Name FROM User WHERE Profile.UserLicense.Name = 'Einstein Agent' AND IsActive = true ORDER BY CreatedDate"
q "Einstein Agent license" \
  "SELECT TotalLicenses, UsedLicenses FROM UserLicense WHERE Name = 'Einstein Agent'"
q "Einstein Agent User profile" \
  "SELECT Id FROM Profile WHERE Name = 'Einstein Agent User'"
q "Agent permission sets" \
  "SELECT Name FROM PermissionSet WHERE Name IN ('AgentforceServiceAgentUser', 'Store_Case_Resolution_Agent')"
q "Org-wide defaults" \
  "SELECT DefaultContactAccess, DefaultCaseAccess, DefaultAccountAccess FROM Organization"
q "Permission sets already on agent users" \
  "SELECT Assignee.Username, PermissionSet.Name FROM PermissionSetAssignment WHERE Assignee.Profile.UserLicense.Name = 'Einstein Agent' AND PermissionSet.IsOwnedByProfile = false ORDER BY Assignee.Username"
