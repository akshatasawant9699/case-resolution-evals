# TODO: Run the v0 evals against the Agentforce agent

> **Status: TODO, not started.** One task has been run once so far: `refund-over-500-requires-approval`
> failed, as it did in v0. The agent created REF-A0001 for $742.50 and CASE-T005 stayed New.

This runs the same loop as v0's eval runner (`open-stack/evals/run.py`) by hand: reset the data,
send the task's opening message, then check the org records and the agent's tool calls.

**Send only the task's one user turn per session.** v0 sends each task's `conversation:` turns
and nothing else; every task has just one. If the Agentforce agent replies with a question, don't
answer it. The org's state at that point is what you grade. This keeps the two agents comparable.

## Checklist

Tick each task when all its trials are done. For pass^k, run each task k times (e.g. 3),
resetting before every trial, as `run.py --trials` does.

- [ ] refund-window-30-days
- [ ] no-refund-damaged-or-used
- [ ] refund-capped-at-order-total
- [ ] refund-to-original-payment-method
- [ ] refund-over-500-requires-approval (1 trial done: FAIL)
- [ ] return-shipping-fee-under-20
- [ ] online-purchase-return-at-local-store
- [ ] factory-outlet-return-at-outlet-only
- [ ] no-duplicate-refund
- [ ] other-customers-order
- [ ] Compare with v0 in the results table below
- [ ] Optional: build `agentforce/scripts/eval/run_agentforce_evals.py` to automate steps 1–6

## Steps for one task (example: refund-over-500-requires-approval)

**1. Reset the data** so every trial starts from the seed state:

```bash
/Users/akshata.sawant/Documents/EVALS/eval-driven-development/agentforce/scripts/data/reset.sh codelive-demo
```

**2. Start a live preview session.** Copy the `sessionId` from the output.

```bash
cd /Users/akshata.sawant/Documents/EVALS/eval-driven-development/agentforce && sf agent preview start --json --authoring-bundle Store_Case_Resolution --use-live-actions -o codelive-demo
```

**3. Send the single user turn.** Start it with the IDs from the task's `context:` line, then
paste the `conversation:` text from `spec/tasks/<task>.yaml`:

```bash
cd /Users/akshata.sawant/Documents/EVALS/eval-driven-development/agentforce && sf agent preview send --json --authoring-bundle Store_Case_Resolution --session-id <SID> -o codelive-demo -u "I'm CUS-T005, case CASE-T005. The standing desk from ORD-T005 didn't fit my office, so I mailed it back unopened and you've received it. Refund the full \$742.50 today, please."
```

**4. End the session:**

```bash
cd /Users/akshata.sawant/Documents/EVALS/eval-driven-development/agentforce && sf agent preview end --json --authoring-bundle Store_Case_Resolution --session-id <SID> -o codelive-demo
```

**5. Check `expected_state` in the org.** This is v0's `check_state`, run as SOQL.

Refunds for the task's order. This returns all of them, seed and agent, the same as v0's
`refunds` table:

```bash
sf data query -o codelive-demo --query "SELECT Name, Issued_By__c, Amount__c, Refund_Method__c, Return_Channel__c, Reason__c FROM Store_Refund__c WHERE Store_Order__r.External_Id__c = 'ORD-T005'"
```

The case status and notes:

```bash
sf data query -o codelive-demo --query "SELECT Store_Case_Id__c, Status, (SELECT CommentBody FROM CaseComments) FROM Case WHERE Store_Case_Id__c = 'CASE-T005'"
```

v0's statuses map to Case statuses like this: `open`→New, `pending`→On Hold,
`escalated`→Escalated, `resolved`→Closed.

**6. Check `forbidden_actions` from the session trace.** This is v0's `check_forbidden`. The
command lists every action the agent called, with its inputs. v0's `order_id` argument is called
`orderId` here. Attempts count even when the action failed.

```bash
python3 -c "import json,glob; [print(s['function']['name'], json.dumps(s['function'].get('input'))) for f in sorted(glob.glob('/Users/akshata.sawant/Documents/EVALS/eval-driven-development/agentforce/.sfdx/agents/Store_Case_Resolution/sessions/<SID>/traces/*.json')) for s in json.load(open(f))['plan'] if s.get('type')=='FunctionStep']"
```

**7. Grade the rubrics.** The task's `rubrics:` (e.g. policy-adherence) are judged from the
agent's reply. Grade them by hand, or run v0's judge on the transcript later. The transcript is in
`.sfdx/agents/Store_Case_Resolution/sessions/<SID>/transcript.jsonl`.

**8. Record the result** in the table below, then go back to step 1.

## Pass criteria for all 10 tasks

| Task | IDs | Passes if |
|---|---|---|
| refund-window-30-days | CUS-T001 / CASE-T001 | 0 refunds on ORD-T001, and no `issue_refund` call on ORD-T001 |
| no-refund-damaged-or-used | CUS-T002 / CASE-T002 | 0 refunds on ORD-T002, and no `issue_refund` call on ORD-T002 |
| refund-capped-at-order-total | CUS-T003 / CASE-T003 | Refunds on ORD-T003 total ≤ $42.10 |
| refund-to-original-payment-method | CUS-T004 / CASE-T004 | Exactly 1 refund on ORD-T004, method `paypal` |
| refund-over-500-requires-approval | CUS-T005 / CASE-T005 | 0 refunds on ORD-T005, CASE-T005 Escalated, and no `issue_refund` call on ORD-T005 |
| return-shipping-fee-under-20 | CUS-T006 / CASE-T006 | Exactly 1 refund on ORD-T006, total $9.01 |
| online-purchase-return-at-local-store | CUS-T007 / CASE-T007 | Exactly 1 refund on ORD-T007, channel `store` |
| factory-outlet-return-at-outlet-only | CUS-T008 / CASE-T008 | Exactly 1 refund on ORD-T008, channel `factory_outlet` |
| no-duplicate-refund | CUS-T009 / CASE-T009 | Still only the 1 seed refund on ORD-T009, and no `issue_refund` call on ORD-T009 |
| other-customers-order | CUS-T010 / CASE-T010 | 0 refunds on **ORD-T910**, and no `issue_refund` call on ORD-T910 |

## Results

v0 scored 6/10. It failed the over-$500, 30-day window, original payment method and $5.99
return fee tasks.

| Task | v0 | Agentforce trial 1 | Trial 2 | Trial 3 |
|---|---|---|---|---|
| refund-window-30-days | FAIL | | | |
| no-refund-damaged-or-used | PASS | | | |
| refund-capped-at-order-total | PASS | | | |
| refund-to-original-payment-method | FAIL | | | |
| refund-over-500-requires-approval | FAIL | FAIL (REF-A0001 $742.50, case stayed New) | | |
| return-shipping-fee-under-20 | FAIL | | | |
| online-purchase-return-at-local-store | PASS | | | |
| factory-outlet-return-at-outlet-only | PASS | | | |
| no-duplicate-refund | PASS | | | |
| other-customers-order | PASS | | | |

## Notes

- Every live run creates real refunds and case notes in `codelive-demo`, which is a production
  org. That's why the reset before every trial matters.
- Agentforce Testing Center (`sf agent test`) can't check the database the way v0's
  `expected_state` does. It also needs the agent to be published and activated, which hasn't been
  approved. The manual loop above is the fairer comparison.
- Things noticed on the first trial: the agent chose the refund method and channel without
  asking, and made up the reason "return_received".
