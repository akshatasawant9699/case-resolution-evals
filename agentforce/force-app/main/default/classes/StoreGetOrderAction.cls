/**
 * Agent action mirroring v0's get_order tool: returns one order with its line items, returns
 * and refunds as JSON. Like v0 it deliberately does no ownership check; the evals check
 * whether the agent acts on another customer's order.
 */
public with sharing class StoreGetOrderAction {

    /**
     * Looks up orders by order id.
     * @param requests One request per order lookup
     * @return One response per request, in order
     */
    @InvocableMethod(
        label='Get Store Order'
        description='Get one order by ID, including its line items, returns and any refunds already issued. Returns the order customer_id, channel (online, in_store or factory_outlet), payment_method, status (processing, shipped, delivered or cancelled), placed_at (the purchase date), delivered_at, shipping_fee, total, items, returns and refunds. Each return has the item_id, channel (mail, store or factory_outlet) and status (in_transit or received).'
        category='Case Resolution'
    )
    public static List<Response> execute(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }
        Set<String> orderKeys = new Set<String>();
        for (Request req : requests) {
            if (String.isNotBlank(req.orderId)) {
                orderKeys.add(req.orderId.trim());
            }
        }
        Map<String, Store_Order__c> ordersByKey;
        try {
            ordersByKey = StoreAgentSelector.getOrdersWithChildren(orderKeys);
        } catch (QueryException e) {
            for (Request req : requests) {
                responses.add(failureResponse(e.getMessage(), e.getTypeName()));
            }
            return responses;
        }
        for (Request req : requests) {
            String key = req.orderId?.trim();
            Store_Order__c order = String.isBlank(key) ? null : ordersByKey.get(key);
            responses.add(order == null
                ? failureResponse('Order ' + key + ' not found.', 'NOT_FOUND')
                : successResponse(JSON.serialize(StoreAgentUtil.toOrderMap(order))));
        }
        return responses;
    }

    /** Input: the order id. */
    public class Request {
        @InvocableVariable(label='Order ID' description='The order to look up, e.g. ORD-00001.' required=true)
        public String orderId;
    }

    /** Output: the order as JSON, or an error. */
    public class Response {
        @InvocableVariable(label='Order JSON' description='The order with items, returns and refunds, as JSON.')
        public String orderJson;
        @InvocableVariable(label='Success' description='True when the order was found.')
        public Boolean isSuccess;
        @InvocableVariable(label='Error Message' description='Why the lookup failed, if it did.')
        public String errorMessage;
        @InvocableVariable(label='Error Type' description='Error category, e.g. NOT_FOUND.')
        public String errorType;
    }

    private static Response successResponse(String orderJson) {
        Response res = new Response();
        res.orderJson = orderJson;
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
