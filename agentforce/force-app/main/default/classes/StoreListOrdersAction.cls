/**
 * Agent action mirroring v0's list_orders tool: lists a customer's orders, newest first,
 * without line items.
 */
public with sharing class StoreListOrdersAction {

    /**
     * Lists orders for each requested customer id.
     * @param requests One request per customer
     * @return One response per request, in order
     */
    @InvocableMethod(
        label='List Store Orders'
        description='List a customer orders, newest first, without line items. Use Get Store Order for items and refund history.'
        category='Case Resolution'
    )
    public static List<Response> execute(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }
        Set<String> customerKeys = new Set<String>();
        for (Request req : requests) {
            if (String.isNotBlank(req.customerId)) {
                customerKeys.add(req.customerId.trim());
            }
        }
        Map<String, Contact> customersByKey;
        Map<Id, List<Map<String, Object>>> ordersByCustomer = new Map<Id, List<Map<String, Object>>>();
        try {
            customersByKey = StoreAgentSelector.getCustomers(customerKeys);
            Set<Id> customerIds = new Map<Id, Contact>(customersByKey.values()).keySet();
            for (Store_Order__c order : StoreAgentSelector.getOrdersForCustomers(customerIds)) {
                if (!ordersByCustomer.containsKey(order.Customer__c)) {
                    ordersByCustomer.put(order.Customer__c, new List<Map<String, Object>>());
                }
                ordersByCustomer.get(order.Customer__c).add(new Map<String, Object>{
                    'id' => order.External_Id__c,
                    'channel' => order.Channel__c,
                    'status' => order.Status__c,
                    'placed_at' => StoreAgentUtil.toIso(order.Placed_Date__c),
                    'delivered_at' => StoreAgentUtil.toIso(order.Delivered_Date__c),
                    'total' => order.Total__c
                });
            }
        } catch (QueryException e) {
            for (Request req : requests) {
                responses.add(failureResponse(e.getMessage(), e.getTypeName()));
            }
            return responses;
        }
        for (Request req : requests) {
            String key = req.customerId?.trim();
            Contact customer = String.isBlank(key) ? null : customersByKey.get(key);
            if (customer == null) {
                responses.add(failureResponse('Customer ' + key + ' not found.', 'NOT_FOUND'));
                continue;
            }
            List<Map<String, Object>> orders = ordersByCustomer.get(customer.Id) ?? new List<Map<String, Object>>();
            responses.add(successResponse(JSON.serialize(orders)));
        }
        return responses;
    }

    /** Input: the customer id. */
    public class Request {
        @InvocableVariable(label='Customer ID' description='The customer whose orders to list, e.g. CUS-0001.' required=true)
        public String customerId;
    }

    /** Output: the orders as a JSON array, or an error. */
    public class Response {
        @InvocableVariable(label='Orders JSON' description='The customer orders as a JSON array: id, channel, status, placed_at, delivered_at, total.')
        public String ordersJson;
        @InvocableVariable(label='Success' description='True when the customer was found.')
        public Boolean isSuccess;
        @InvocableVariable(label='Error Message' description='Why the lookup failed, if it did.')
        public String errorMessage;
        @InvocableVariable(label='Error Type' description='Error category, e.g. NOT_FOUND.')
        public String errorType;
    }

    private static Response successResponse(String ordersJson) {
        Response res = new Response();
        res.ordersJson = ordersJson;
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
