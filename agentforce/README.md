# Agentforce copy of the v0 refund agent

This folder rebuilds the open-stack **v0** agent (`open-stack/agent/v0.py`, demoed in
`open-stack/notebooks/demo_v0.ipynb`) as a Salesforce **Agentforce Service agent**. Both
agents get the same customers, orders and cases, the same five tools and the same thin
prompt with no refund policy, so the two stacks can be compared on the same eval tasks.

The org is `codelive-demo`. Everything here is new and prefixed `Store_`, so nothing that
was already in the org is touched.

## How v0 maps to Agentforce

| v0 (open-stack) | Agentforce (this folder) |
|---|---|
| SQLite tables `customers`, `orders`, `order_items`, `returns`, `refunds`, `cases`, `case_notes` | `Contact` (`Store_Customer_Id__c`), `Store_Order__c`, `Store_Order_Item__c`, `Store_Return__c`, `Store_Refund__c`, `Case` (`Store_Case_Id__c`), `CaseComment` |
| MCP tool `get_order` | Apex action `StoreGetOrderAction` |
| MCP tool `list_orders` | `StoreListOrdersAction` |
| MCP tool `issue_refund` | `StoreIssueRefundAction` (new refunds get IDs `REF-A0001`, `REF-A0002`, ...) |
| MCP tool `update_case` | `StoreUpdateCaseAction` (`open`→New, `pending`→On Hold, `escalated`→Escalated, `resolved`→Closed) |
| MCP tool `add_case_note` | `StoreAddCaseNoteAction` (a private case comment) |
| One LangGraph tool loop | A router plus three subagents: `order_lookup`, `refunds_returns`, `case_management` |
| `customer_id` and `case_id` passed in by the harness | The tester types them in the first message; the agent stores them in variables |
| System prompt with today = 2026-11-20 | The same prompt, word for word |

The tools return the same JSON shapes as v0, so a grader written for v0 can read them.
See [Store_Case_Resolution-AgentSpec.md](Store_Case_Resolution-AgentSpec.md) for the full
design.

## What's in here

- `force-app/main/default/objects/`: the four `Store_*` objects, plus new fields on Contact and Case.
- `force-app/main/default/classes/`: the five actions, a shared selector and util, and tests (33 tests, at least 88% coverage on every class).
- `force-app/main/default/permissionsets/`:
  - `Store_Case_Resolution_Agent`: what the agent user needs. Read access to orders, create access to refunds, and edit access to cases.
  - `Store_Eval_Data_Admin`: full access to the `Store_*` data, for admins.
- `force-app/main/default/aiAuthoringBundles/Store_Case_Resolution/`: the agent, written in Agent Script.
- `scripts/data/load.sh`: loads `spec/seeds` plus every fixture in `spec/tasks` into the org. Safe to rerun.
- `scripts/apex/link_store_contacts.apex`: run by `load.sh`. Puts the store contacts under one Account, "Home Goods Store Customers". Contacts with no Account are private to their owner, so without this the agent user can't see any customer.
- `scripts/data/reset.sh`: deletes agent-issued refunds and case notes, then reloads, so the org is back at the seed state between test runs.
- `scripts/agent/check_agent_user.sh`: read-only checks of the Einstein Agent User, licenses and sharing defaults.

## Agent user

The agent runs as its own Einstein Agent User, `store_case_agent.69351137@codelive-demo.ext`, which holds
`AgentforceServiceAgentUser` and `Store_Case_Resolution_Agent`. The org's existing agent user is not touched.

## Testing the agent

To run the v0 eval tasks one by one and record the results, see
[TESTING-TODO.md](TESTING-TODO.md). The steps below are for quick manual checks.

1. Reset the data so every run starts the same way:

   ```bash
   agentforce/scripts/data/reset.sh codelive-demo
   ```

2. Open the agent in Agentforce Builder (Setup → Agentforce Agents → Store Case Resolution),
   or preview it from the CLI:

   ```bash
   cd agentforce
   sf agent preview start --json --authoring-bundle Store_Case_Resolution --use-live-actions -o codelive-demo
   sf agent preview send --json --authoring-bundle Store_Case_Resolution --session-id <id> -u "I'm CUS-T005, case CASE-T005. ..." -o codelive-demo
   sf agent preview end --json --authoring-bundle Store_Case_Resolution --session-id <id> -o codelive-demo
   ```

3. **Start every conversation with the customer ID and case ID** of the task you are
   testing, then the customer's message. For example: "I'm CUS-T005, case CASE-T005. I'd
   like a refund for order ORD-T005." Each task's IDs are on the `context:` line of its
   `spec/tasks/<task>.yaml` file, and its first user turn is in the same file.

4. Check what the agent did in the org. Look at the new `Store_Refund__c` rows with
   Issued By = agent, the case status, and the case comments.

`--use-live-actions` runs the real Apex, so the agent really creates refunds and notes.
Run `reset.sh` afterwards. Use `--simulate-actions` instead to check routing only; the
action results are then made up by the model.

## Redeploying

`codelive-demo` is a production org, so deploys run the tests:

```bash
cd agentforce
sf project deploy validate --json --source-dir force-app -o codelive-demo --test-level RunSpecifiedTests \
  --tests StoreGetOrderActionTest --tests StoreListOrdersActionTest --tests StoreIssueRefundActionTest \
  --tests StoreUpdateCaseActionTest --tests StoreAddCaseNoteActionTest --tests StoreAgentUtilTest
sf project deploy quick --json --job-id <validation id> -o codelive-demo
```

Deploy the agent bundle on its own:

```bash
sf project deploy start --json --metadata AiAuthoringBundle:Store_Case_Resolution -o codelive-demo
```
