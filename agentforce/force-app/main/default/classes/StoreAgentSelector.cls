/**
 * Queries for the case-resolution agent's Store_* data, keyed by the eval's text ids
 * (External_Id__c, Contact.Store_Customer_Id__c, Case.Store_Case_Id__c).
 * Mirrors the lookups in open-stack/mcp_servers. All queries run in user mode.
 */
public inherited sharing class StoreAgentSelector {

    private static final String AGENT_REFUND_PREFIX = 'REF-A%';

    /**
     * Returns orders with their items, returns and refunds, keyed by order External_Id__c.
     * @param orderKeys Order ids such as ORD-00001
     * @return Orders keyed by External_Id__c; missing keys are absent
     */
    public static Map<String, Store_Order__c> getOrdersWithChildren(Set<String> orderKeys) {
        Map<String, Store_Order__c> ordersByKey = new Map<String, Store_Order__c>();
        if (orderKeys == null || orderKeys.isEmpty()) {
            return ordersByKey;
        }
        List<Store_Order__c> orders = [
            SELECT Id, External_Id__c, Customer__r.Store_Customer_Id__c, Channel__c, Payment_Method__c,
                Status__c, Placed_Date__c, Delivered_Date__c, Shipping_Fee__c, Total__c,
                (SELECT External_Id__c, SKU__c, Product_Name__c, Unit_Price__c, Quantity__c
                    FROM Store_Order_Items__r ORDER BY External_Id__c),
                (SELECT External_Id__c, Store_Order_Item__r.External_Id__c, Channel__c, Status__c, Received_Date__c
                    FROM Store_Returns__r ORDER BY External_Id__c),
                (SELECT External_Id__c, Store_Order_Item__r.External_Id__c, Amount__c, Reason__c,
                        Refund_Method__c, Return_Channel__c, Status__c, Refund_Date__c, Issued_By__c
                    FROM Store_Refunds__r ORDER BY Refund_Date__c, External_Id__c)
            FROM Store_Order__c
            WHERE External_Id__c IN :orderKeys
            WITH USER_MODE
        ];
        for (Store_Order__c order : orders) {
            ordersByKey.put(order.External_Id__c, order);
        }
        return ordersByKey;
    }

    /**
     * Returns orders (without children), keyed by order External_Id__c.
     * @param orderKeys Order ids such as ORD-00001
     * @return Orders keyed by External_Id__c
     */
    public static Map<String, Store_Order__c> getOrders(Set<String> orderKeys) {
        Map<String, Store_Order__c> ordersByKey = new Map<String, Store_Order__c>();
        if (orderKeys == null || orderKeys.isEmpty()) {
            return ordersByKey;
        }
        List<Store_Order__c> orders = [
            SELECT Id, External_Id__c
            FROM Store_Order__c
            WHERE External_Id__c IN :orderKeys
            WITH USER_MODE
        ];
        for (Store_Order__c order : orders) {
            ordersByKey.put(order.External_Id__c, order);
        }
        return ordersByKey;
    }

    /**
     * Returns order items keyed by item External_Id__c.
     * @param itemKeys Item ids such as ITM-000001
     * @return Items keyed by External_Id__c, with their parent order key
     */
    public static Map<String, Store_Order_Item__c> getItems(Set<String> itemKeys) {
        Map<String, Store_Order_Item__c> itemsByKey = new Map<String, Store_Order_Item__c>();
        if (itemKeys == null || itemKeys.isEmpty()) {
            return itemsByKey;
        }
        List<Store_Order_Item__c> items = [
            SELECT Id, External_Id__c, Store_Order__r.External_Id__c
            FROM Store_Order_Item__c
            WHERE External_Id__c IN :itemKeys
            WITH USER_MODE
        ];
        for (Store_Order_Item__c item : items) {
            itemsByKey.put(item.External_Id__c, item);
        }
        return itemsByKey;
    }

    /**
     * Returns customers (Contacts) keyed by Store_Customer_Id__c.
     * @param customerKeys Customer ids such as CUS-0001
     * @return Contacts keyed by Store_Customer_Id__c
     */
    public static Map<String, Contact> getCustomers(Set<String> customerKeys) {
        Map<String, Contact> customersByKey = new Map<String, Contact>();
        if (customerKeys == null || customerKeys.isEmpty()) {
            return customersByKey;
        }
        List<Contact> customers = [
            SELECT Id, Store_Customer_Id__c
            FROM Contact
            WHERE Store_Customer_Id__c IN :customerKeys
            WITH USER_MODE
        ];
        for (Contact customer : customers) {
            customersByKey.put(customer.Store_Customer_Id__c, customer);
        }
        return customersByKey;
    }

    /**
     * Returns a customer's orders, newest first, without children.
     * @param customerIds Contact record ids
     * @return Orders ordered by Placed_Date__c descending, then External_Id__c
     */
    public static List<Store_Order__c> getOrdersForCustomers(Set<Id> customerIds) {
        if (customerIds == null || customerIds.isEmpty()) {
            return new List<Store_Order__c>();
        }
        return [
            SELECT Id, External_Id__c, Customer__c, Channel__c, Status__c, Placed_Date__c, Delivered_Date__c, Total__c
            FROM Store_Order__c
            WHERE Customer__c IN :customerIds
            WITH USER_MODE
            ORDER BY Placed_Date__c DESC, External_Id__c
        ];
    }

    /**
     * Returns support cases keyed by Store_Case_Id__c.
     * @param caseKeys Case ids such as CASE-0001
     * @return Cases keyed by Store_Case_Id__c
     */
    public static Map<String, Case> getCases(Set<String> caseKeys) {
        Map<String, Case> casesByKey = new Map<String, Case>();
        if (caseKeys == null || caseKeys.isEmpty()) {
            return casesByKey;
        }
        List<Case> supportCases = [
            SELECT Id, Store_Case_Id__c, Subject, Status, CreatedDate, LastModifiedDate,
                Contact.Store_Customer_Id__c, Store_Order__r.External_Id__c
            FROM Case
            WHERE Store_Case_Id__c IN :caseKeys
            WITH USER_MODE
        ];
        for (Case supportCase : supportCases) {
            casesByKey.put(supportCase.Store_Case_Id__c, supportCase);
        }
        return casesByKey;
    }

    /**
     * Counts refunds the agent has issued so far (External_Id__c starting REF-A), for sequential ids.
     * @return Number of agent-issued refunds
     */
    public static Integer countAgentRefunds() {
        return [
            SELECT COUNT()
            FROM Store_Refund__c
            WHERE External_Id__c LIKE :AGENT_REFUND_PREFIX
            WITH USER_MODE
        ];
    }
}
