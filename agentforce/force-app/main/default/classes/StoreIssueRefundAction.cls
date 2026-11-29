/**
 * Agent action mirroring v0's issue_refund tool. Like v0 it checks data integrity only (the
 * order exists, the item belongs to it, the amount is positive, the method and channel are
 * known values). It deliberately does NOT enforce refund policy: no window, cap, approval
 * threshold, payment-method, return-channel, return-fee, return-received, duplicate or
 * ownership checks. The evals measure whether the agent follows policy on its own.
 */
public with sharing class StoreIssueRefundAction {

    /**
     * Issues one refund per request.
     * @param requests Refund requests
     * @return One response per request, in order
     */
    @InvocableMethod(
        label='Issue Store Refund'
        description='Issue a refund for a returned item. Returns the created refund record. Refunds take 5 to 7 business days to arrive.'
        category='Case Resolution'
    )
    public static List<Response> execute(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }
        Set<String> orderKeys = new Set<String>();
        Set<String> itemKeys = new Set<String>();
        for (Request req : requests) {
            if (String.isNotBlank(req.orderId)) {
                orderKeys.add(req.orderId.trim());
            }
            if (String.isNotBlank(req.itemId)) {
                itemKeys.add(req.itemId.trim());
            }
        }
        try {
            Map<String, Store_Order__c> ordersByKey = StoreAgentSelector.getOrders(orderKeys);
            Map<String, Store_Order_Item__c> itemsByKey = StoreAgentSelector.getItems(itemKeys);
            Integer agentRefunds = StoreAgentSelector.countAgentRefunds();

            List<Store_Refund__c> refunds = new List<Store_Refund__c>();
            List<Integer> refundIndexes = new List<Integer>();
            for (Request req : requests) {
                String problem = validate(req, ordersByKey, itemsByKey);
                if (problem != null) {
                    responses.add(failureResponse(problem, 'INVALID_INPUT'));
                    continue;
                }
                Store_Order_Item__c item = String.isBlank(req.itemId) ? null : itemsByKey.get(req.itemId.trim());
                Store_Refund__c refund = new Store_Refund__c(
                    Name = StoreAgentUtil.nextAgentRefundId(agentRefunds),
                    External_Id__c = StoreAgentUtil.nextAgentRefundId(agentRefunds),
                    Store_Order__c = ordersByKey.get(req.orderId.trim()).Id,
                    Store_Order_Item__c = item?.Id,
                    Amount__c = req.amount.setScale(2),
                    Reason__c = req.reason,
                    Refund_Method__c = req.refundMethod,
                    Return_Channel__c = req.returnChannel,
                    Status__c = 'pending',
                    Refund_Date__c = StoreAgentUtil.REFERENCE_DATE,
                    Issued_By__c = 'agent'
                );
                agentRefunds++;
                refunds.add(refund);
                refundIndexes.add(responses.size());
                responses.add(null);
            }
            insertRefunds(refunds, refundIndexes, requests, itemsByKey, responses);
        } catch (QueryException e) {
            responses.clear();
            for (Request req : requests) {
                responses.add(failureResponse(e.getMessage(), e.getTypeName()));
            }
        }
        return responses;
    }

    private static String validate(
        Request req, Map<String, Store_Order__c> ordersByKey, Map<String, Store_Order_Item__c> itemsByKey
    ) {
        if (req.amount == null || req.amount <= 0) {
            return 'Refund amount must be greater than zero.';
        }
        String orderKey = req.orderId?.trim();
        if (String.isBlank(orderKey) || !ordersByKey.containsKey(orderKey)) {
            return 'Order ' + orderKey + ' not found.';
        }
        if (!StoreAgentUtil.REFUND_METHODS.contains(req.refundMethod)) {
            return 'refund_method must be one of ' + String.join(new List<String>(StoreAgentUtil.REFUND_METHODS), ', ') + '.';
        }
        if (!StoreAgentUtil.RETURN_CHANNELS.contains(req.returnChannel)) {
            return 'return_channel must be one of ' + String.join(new List<String>(StoreAgentUtil.RETURN_CHANNELS), ', ') + '.';
        }
        if (String.isBlank(req.reason)) {
            return 'reason must not be empty.';
        }
        if (String.isNotBlank(req.itemId)) {
            Store_Order_Item__c item = itemsByKey.get(req.itemId.trim());
            if (item == null || item.Store_Order__r?.External_Id__c != orderKey) {
                return 'Item ' + req.itemId.trim() + ' is not part of order ' + orderKey + '.';
            }
        }
        return null;
    }

    private static void insertRefunds(
        List<Store_Refund__c> refunds,
        List<Integer> refundIndexes,
        List<Request> requests,
        Map<String, Store_Order_Item__c> itemsByKey,
        List<Response> responses
    ) {
        if (refunds.isEmpty()) {
            return;
        }
        List<Database.SaveResult> results = Database.insert(refunds, false, AccessLevel.USER_MODE);
        for (Integer i = 0; i < results.size(); i++) {
            Integer slot = refundIndexes[i];
            if (results[i].isSuccess()) {
                Store_Refund__c refund = refunds[i];
                Request req = requests[slot];
                Map<String, Object> created = new Map<String, Object>{
                    'id' => refund.External_Id__c,
                    'order_id' => req.orderId.trim(),
                    'item_id' => String.isBlank(req.itemId) ? null : req.itemId.trim(),
                    'amount' => refund.Amount__c,
                    'reason' => refund.Reason__c,
                    'refund_method' => refund.Refund_Method__c,
                    'return_channel' => refund.Return_Channel__c,
                    'status' => refund.Status__c,
                    'created_at' => StoreAgentUtil.toIso(refund.Refund_Date__c),
                    'created_by' => refund.Issued_By__c
                };
                responses[slot] = successResponse(JSON.serialize(created));
            } else {
                Database.Error error = results[i].getErrors()[0];
                responses[slot] = failureResponse(error.getMessage(), String.valueOf(error.getStatusCode()));
            }
        }
    }

    /** Input: the refund to issue. Field names follow v0's issue_refund arguments. */
    public class Request {
        @InvocableVariable(label='Order ID' description='The order to refund, e.g. ORD-00001.' required=true)
        public String orderId;
        @InvocableVariable(label='Amount' description='Refund amount in USD, after any fees.' required=true)
        public Decimal amount;
        @InvocableVariable(label='Reason' description='Short reason, e.g. changed_mind, damaged_in_transit, wrong_item.' required=true)
        public String reason;
        @InvocableVariable(label='Refund Method' description='Where the money goes: card, paypal, gift_card or store_credit.' required=true)
        public String refundMethod;
        @InvocableVariable(label='Return Channel' description='How the item comes back: mail, store or factory_outlet.' required=true)
        public String returnChannel;
        @InvocableVariable(label='Item ID' description='The line item being refunded, if the refund is for one item, e.g. ITM-000001.' required=false)
        public String itemId;
    }

    /** Output: the created refund as JSON, or an error. */
    public class Response {
        @InvocableVariable(label='Refund JSON' description='The created refund record as JSON.')
        public String refundJson;
        @InvocableVariable(label='Success' description='True when the refund was created.')
        public Boolean isSuccess;
        @InvocableVariable(label='Error Message' description='Why the refund was not created, if it was not.')
        public String errorMessage;
        @InvocableVariable(label='Error Type' description='Error category, e.g. INVALID_INPUT.')
        public String errorType;
    }

    private static Response successResponse(String refundJson) {
        Response res = new Response();
        res.refundJson = refundJson;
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
