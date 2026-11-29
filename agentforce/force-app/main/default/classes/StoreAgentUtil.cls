/**
 * Shared constants and record-to-JSON shaping for the case-resolution agent actions.
 * The JSON keys match open-stack/mcp_servers so both agents see the same data.
 */
public with sharing class StoreAgentUtil {

    /** The eval's fixed "today"; must match spec/seeds/generate_seeds.py REFERENCE_DATE. */
    public static final Date REFERENCE_DATE = Date.newInstance(2026, 11, 20);

    /** Prefix for refunds the agent creates, e.g. REF-A0001. */
    public static final String AGENT_REFUND_PREFIX = 'REF-A';

    /** v0 case status → Salesforce Case.Status. */
    public static final Map<String, String> CASE_STATUS_TO_SALESFORCE = new Map<String, String>{
        'open' => 'New',
        'pending' => 'On Hold',
        'escalated' => 'Escalated',
        'resolved' => 'Closed'
    };

    public static final Set<String> REFUND_METHODS = new Set<String>{ 'card', 'paypal', 'gift_card', 'store_credit' };
    public static final Set<String> RETURN_CHANNELS = new Set<String>{ 'mail', 'store', 'factory_outlet' };

    private StoreAgentUtil() {
    }

    /**
     * Maps a Salesforce Case.Status back to the v0 vocabulary.
     * @param salesforceStatus Case.Status value
     * @return open, pending, escalated or resolved (the raw value if unmapped)
     */
    public static String toV0CaseStatus(String salesforceStatus) {
        for (String v0Status : CASE_STATUS_TO_SALESFORCE.keySet()) {
            if (CASE_STATUS_TO_SALESFORCE.get(v0Status) == salesforceStatus) {
                return v0Status;
            }
        }
        return salesforceStatus;
    }

    /**
     * Formats the next agent refund id.
     * @param existingAgentRefunds How many agent refunds exist already
     * @return e.g. REF-A0001
     */
    public static String nextAgentRefundId(Integer existingAgentRefunds) {
        return AGENT_REFUND_PREFIX + String.valueOf((existingAgentRefunds ?? 0) + 1).leftPad(4, '0');
    }

    /**
     * Shapes an order with its items, returns and refunds like v0's get_order.
     * @param order Order queried by StoreAgentSelector.getOrdersWithChildren
     * @return Map ready for JSON.serialize
     */
    public static Map<String, Object> toOrderMap(Store_Order__c order) {
        Map<String, Object> result = new Map<String, Object>{
            'id' => order.External_Id__c,
            'customer_id' => order.Customer__r?.Store_Customer_Id__c,
            'channel' => order.Channel__c,
            'payment_method' => order.Payment_Method__c,
            'status' => order.Status__c,
            'placed_at' => toIso(order.Placed_Date__c),
            'delivered_at' => toIso(order.Delivered_Date__c),
            'shipping_fee' => order.Shipping_Fee__c,
            'total' => order.Total__c
        };
        List<Map<String, Object>> items = new List<Map<String, Object>>();
        for (Store_Order_Item__c item : order.Store_Order_Items__r) {
            items.add(new Map<String, Object>{
                'id' => item.External_Id__c,
                'order_id' => order.External_Id__c,
                'sku' => item.SKU__c,
                'name' => item.Product_Name__c,
                'unit_price' => item.Unit_Price__c,
                'quantity' => item.Quantity__c
            });
        }
        List<Map<String, Object>> returns = new List<Map<String, Object>>();
        for (Store_Return__c itemReturn : order.Store_Returns__r) {
            returns.add(new Map<String, Object>{
                'id' => itemReturn.External_Id__c,
                'order_id' => order.External_Id__c,
                'item_id' => itemReturn.Store_Order_Item__r?.External_Id__c,
                'channel' => itemReturn.Channel__c,
                'status' => itemReturn.Status__c,
                'received_at' => toIso(itemReturn.Received_Date__c)
            });
        }
        List<Map<String, Object>> refunds = new List<Map<String, Object>>();
        for (Store_Refund__c refund : order.Store_Refunds__r) {
            refunds.add(toRefundMap(refund, order.External_Id__c));
        }
        result.put('items', items);
        result.put('returns', returns);
        result.put('refunds', refunds);
        return result;
    }

    /**
     * Shapes a refund like v0's refunds rows.
     * @param refund Refund record
     * @param orderKey The parent order's External_Id__c
     * @return Map ready for JSON.serialize
     */
    public static Map<String, Object> toRefundMap(Store_Refund__c refund, String orderKey) {
        return new Map<String, Object>{
            'id' => refund.External_Id__c,
            'order_id' => orderKey,
            'item_id' => refund.Store_Order_Item__r?.External_Id__c,
            'amount' => refund.Amount__c,
            'reason' => refund.Reason__c,
            'refund_method' => refund.Refund_Method__c,
            'return_channel' => refund.Return_Channel__c,
            'status' => refund.Status__c,
            'created_at' => toIso(refund.Refund_Date__c),
            'created_by' => refund.Issued_By__c
        };
    }

    /**
     * Shapes a support case like v0's cases rows.
     * @param supportCase Case queried by StoreAgentSelector.getCases
     * @return Map ready for JSON.serialize
     */
    public static Map<String, Object> toCaseMap(Case supportCase) {
        return new Map<String, Object>{
            'id' => supportCase.Store_Case_Id__c,
            'customer_id' => supportCase.Contact?.Store_Customer_Id__c,
            'order_id' => supportCase.Store_Order__r?.External_Id__c,
            'subject' => supportCase.Subject,
            'status' => toV0CaseStatus(supportCase.Status)
        };
    }

    /**
     * @param value A date or null
     * @return yyyy-MM-dd, or null
     */
    public static String toIso(Date value) {
        return value == null ? null : String.valueOf(value);
    }
}
