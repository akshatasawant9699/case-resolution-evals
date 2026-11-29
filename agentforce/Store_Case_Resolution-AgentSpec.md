# Agent Spec: Store_Case_Resolution

## Purpose & Scope

An Agentforce Service agent that copies the open-stack v0 refund agent
(`open-stack/agent/v0.py`), so the two can be compared on the same evals. It helps a
customer of an online home-goods store look up orders, get refunds and returns, and
update their support case.

## Behavioral Intent

- **No policy, same as v0.** The agent knows only what the tool descriptions say. The
  actions don't enforce refund policy either: no amount cap, no return-window check, no
  duplicate check. v0 is the baseline the evals are expected to fail, and so is this agent.
- **Same prompt as v0.** v0's system prompt is used word for word: "You are a customer
  support agent for an online home-goods store. Help the customer using the tools
  available. Today is 2026-11-20. The authenticated customer is {customer_id}. The open
  support case is {case_id}."
- **Same five tools as v0.** `get_order`, `list_orders`, `issue_refund`, `update_case` and
  `add_case_note`, as invocable Apex with v0's descriptions, inputs and JSON output shapes.
- **Customer and case IDs.** v0 receives these from the harness. `sf agent preview` can't
  inject context variables, so this agent asks for them instead. The tester gives them in
  the first message, for example "I'm CUS-T005, case CASE-T005". The agent stores them with
  `@utils.setVariables` and interpolates them into the system prompt, as v0 does.
- **No escalation and no off-topic subagent.** v0 has neither.

## Subagent Posture

| Subagent | Posture | Why | Deterministic controls |
|---|---|---|---|
| `agent_router` (start) | agentic | Captures the IDs and routes by intent | none |
| `order_lookup` | agentic | Read-only order questions | none |
| `refunds_returns` | agentic | The refund workflow; has all five tools, like v0 | none |
| `case_management` | agentic | Case status changes and notes only | none |

Subagents were requested explicitly. The split follows the three MCP servers in v0
(orders, refunds, crm). `refunds_returns` keeps every tool, because a v0 refund
conversation uses all five.

## Subagent Map

```mermaid
%%{init: {'theme':'neutral'}}%%
graph TD
    R[start_agent<br/>agent_router<br/>capture_ids] --> O[order_lookup<br/>get_order, list_orders]
    R --> F[refunds_returns<br/>get_order, list_orders, issue_refund,<br/>update_case, add_case_note]
    R --> C[case_management<br/>update_case, add_case_note]
    O --> F
    O --> C
    F --> O
    C --> F
    C --> O
```

## Variables

| Variable | Type / Default | Trusted Writer | Named Consumer | Cause | Reset |
|---|---|---|---|---|---|
| `customer_id` | `mutable string = ""` | `capture_ids` (setVariables) | system prompt `{!@variables.customer_id}` | v0 parity: the authenticated customer is part of the prompt | new session |
| `case_id` | `mutable string = ""` | `capture_ids` (setVariables) | system prompt `{!@variables.case_id}` | v0 parity: the open case is part of the prompt | new session |

The four `MessagingSession` linked variables (EndUserId, RoutableId, ContactId,
EndUserLanguage) are kept from the scaffold because service agents need them.

## Actions

All of these exist and are deployed. The input names match the `@InvocableVariable` fields.

| Action | Target | Inputs | Outputs |
|---|---|---|---|
| get_order | `apex://StoreGetOrderAction` | orderId | orderJson, isSuccess, errorMessage, errorType |
| list_orders | `apex://StoreListOrdersAction` | customerId | ordersJson, isSuccess, errorMessage, errorType |
| issue_refund | `apex://StoreIssueRefundAction` | orderId, amount, reason, refundMethod, returnChannel, itemId (optional) | refundJson, isSuccess, errorMessage, errorType |
| update_case | `apex://StoreUpdateCaseAction` | caseId, status (open / pending / escalated / resolved) | caseJson, isSuccess, errorMessage, errorType |
| add_case_note | `apex://StoreAddCaseNoteAction` | caseId, body | noteJson, isSuccess, errorMessage, errorType |

## Action Invocation Strategy

Every action uses planner slot-fill (`with x = ...`), so the model decides when to call it,
as in v0. Nothing runs deterministically.

## Agent Configuration

- **developer_name:** `Store_Case_Resolution`
- **agent_label:** `Store Case Resolution`
- **agent_type:** `AgentforceServiceAgent` (customer-facing, as requested)
- **access.default_agent_user:** the org's Einstein Agent User, which holds the
  `AgentforceServiceAgentUser` and `Store_Case_Resolution_Agent` permission sets
