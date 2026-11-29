/**
 * Agent action mirroring v0's update_case tool: sets a support case's status.
 * v0 statuses map to Case.Status as open → New, pending → On Hold, escalated → Escalated,
 * resolved → Closed.
 */
public with sharing class StoreUpdateCaseAction {

    /**
     * Updates the status of each requested case.
     * @param requests One request per case
     * @return One response per request, in order
     */
    @InvocableMethod(
        label='Update Store Case'
        description='Set a support case status. Use "escalated" when a supervisor must approve, "resolved" when the issue is handled, "pending" when waiting on the customer. Returns the updated case.'
        category='Case Resolution'
    )
    public static List<Response> execute(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }
        Set<String> caseKeys = new Set<String>();
        for (Request req : requests) {
            if (String.isNotBlank(req.caseId)) {
                caseKeys.add(req.caseId.trim());
            }
        }
        try {
            Map<String, Case> casesByKey = StoreAgentSelector.getCases(caseKeys);
            List<Case> updates = new List<Case>();
            List<Case> updatedCases = new List<Case>();
            List<Integer> updateIndexes = new List<Integer>();
            for (Request req : requests) {
                String key = req.caseId?.trim();
                Case supportCase = String.isBlank(key) ? null : casesByKey.get(key);
                String status = req.status?.trim()?.toLowerCase();
                if (supportCase == null) {
                    responses.add(failureResponse('Case ' + key + ' not found.', 'NOT_FOUND'));
                } else if (!StoreAgentUtil.CASE_STATUS_TO_SALESFORCE.containsKey(status)) {
                    responses.add(failureResponse('status must be one of open, pending, escalated, resolved.', 'INVALID_INPUT'));
                } else {
                    supportCase.Status = StoreAgentUtil.CASE_STATUS_TO_SALESFORCE.get(status);
                    // Write only Status: the queried record also carries read-only lookup fields.
                    updates.add(new Case(Id = supportCase.Id, Status = supportCase.Status));
                    updatedCases.add(supportCase);
                    updateIndexes.add(responses.size());
                    responses.add(null);
                }
            }
            if (!updates.isEmpty()) {
                List<Database.SaveResult> results = Database.update(updates, false, AccessLevel.USER_MODE);
                for (Integer i = 0; i < results.size(); i++) {
                    Integer slot = updateIndexes[i];
                    responses[slot] = results[i].isSuccess()
                        ? successResponse(JSON.serialize(StoreAgentUtil.toCaseMap(updatedCases[i])))
                        : failureResponse(results[i].getErrors()[0].getMessage(), String.valueOf(results[i].getErrors()[0].getStatusCode()));
                }
            }
        } catch (QueryException e) {
            responses.clear();
            for (Request req : requests) {
                responses.add(failureResponse(e.getMessage(), e.getTypeName()));
            }
        }
        return responses;
    }

    /** Input: the case and its new status. */
    public class Request {
        @InvocableVariable(label='Case ID' description='The support case to update, e.g. CASE-0001.' required=true)
        public String caseId;
        @InvocableVariable(label='Status' description='New status: open, pending, escalated or resolved.' required=true)
        public String status;
    }

    /** Output: the updated case as JSON, or an error. */
    public class Response {
        @InvocableVariable(label='Case JSON' description='The updated case as JSON: id, customer_id, order_id, subject, status.')
        public String caseJson;
        @InvocableVariable(label='Success' description='True when the case was updated.')
        public Boolean isSuccess;
        @InvocableVariable(label='Error Message' description='Why the update failed, if it did.')
        public String errorMessage;
        @InvocableVariable(label='Error Type' description='Error category, e.g. NOT_FOUND.')
        public String errorType;
    }

    private static Response successResponse(String caseJson) {
        Response res = new Response();
        res.caseJson = caseJson;
        res.isSuccess = true;
        return res;
    }

    private static Response failureResponse(String message, String type) {
        Response res = new Response();
        res.isSuccess = false;
        res.errorMessage = message;
        res.errorType = type;
        return res;
    }
}
