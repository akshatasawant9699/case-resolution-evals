/**
 * Test data for the case-resolution agent actions. Named Store* so it doesn't collide with
 * the org's existing TestDataFactory. Builds one customer with one delivered online order
 * (two items, one received return, one seed refund) and one open case, using the same ids
 * style as spec/seeds.
 */
@isTest
public class StoreTestDataFactory {

    public static final String CUSTOMER_KEY = 'CUS-TST1';
    public static final String OTHER_CUSTOMER_KEY = 'CUS-TST2';
    public static final String ORDER_KEY = 'ORD-TST01';
    public static final String OTHER_ORDER_KEY = 'ORD-TST02';
    public static final String ITEM_KEY = 'ITM-TST001';
    public static final String SECOND_ITEM_KEY = 'ITM-TST002';
    public static final String OTHER_ITEM_KEY = 'ITM-TST003';
    public static final String RETURN_KEY = 'RET-TST1';
    public static final String SEED_REFUND_KEY = 'REF-TST1';
    public static final String CASE_KEY = 'CASE-TST1';
    public static final Decimal ITEM_PRICE = 64.00;
    public static final Decimal SECOND_ITEM_PRICE = 15.00;
    public static final Decimal ORDER_TOTAL = 84.99;

    public static final String AGENT_USER_ALIAS = 'storeagt';
    public static final String PERMISSION_SET_NAME = 'Store_Case_Resolution_Agent';

    /**
     * Creates a Standard User holding the Store_Case_Resolution_Agent permission set, then builds
     * the scenario as that user so it owns the records. The actions query in user mode, so tests
     * must run as a user with the permission set, like the agent user does.
     */
    public static void createAgentUserWithScenario() {
        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        String unique = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
        User agentUser = new User(
            Alias = AGENT_USER_ALIAS, LastName = 'Store Agent Test', Email = 'store.agent.test@example.invalid',
            Username = 'store.agent.' + unique + '@example.invalid', ProfileId = standardProfile.Id,
            EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'America/Los_Angeles'
        );
        insert agentUser;
        PermissionSet permissionSet = [SELECT Id FROM PermissionSet WHERE Name = :PERMISSION_SET_NAME LIMIT 1];
        insert new PermissionSetAssignment(AssigneeId = agentUser.Id, PermissionSetId = permissionSet.Id);
        System.runAs(agentUser) {
            createScenario();
        }
    }

    /**
     * @return The user created by createAgentUserWithScenario
     */
    public static User getAgentUser() {
        return [SELECT Id FROM User WHERE Alias = :AGENT_USER_ALIAS AND LastName = 'Store Agent Test' LIMIT 1];
    }

    /**
     * Creates the full scenario: two customers, two orders, items, a return, a seed refund and a case.
     */
    public static void createScenario() {
        List<Contact> customers = createCustomers(new List<String>{ CUSTOMER_KEY, OTHER_CUSTOMER_KEY }, true);
        Store_Order__c order = createOrder(ORDER_KEY, customers[0].Id, Date.newInstance(2026, 11, 10), ORDER_TOTAL, false);
        Store_Order__c otherOrder = createOrder(OTHER_ORDER_KEY, customers[0].Id, Date.newInstance(2026, 11, 15), 20.00, false);
        insert new List<Store_Order__c>{ order, otherOrder };

        List<Store_Order_Item__c> items = new List<Store_Order_Item__c>{
            createItem(ITEM_KEY, order.Id, 'SKU-LAMP', 'Desk lamp', ITEM_PRICE),
            createItem(SECOND_ITEM_KEY, order.Id, 'SKU-CABLE', 'USB-C cable', SECOND_ITEM_PRICE),
            createItem(OTHER_ITEM_KEY, otherOrder.Id, 'SKU-MUG', 'Mug', 20.00)
        };
        insert items;

        insert new Store_Return__c(
            Name = RETURN_KEY, External_Id__c = RETURN_KEY, Store_Order__c = order.Id,
            Store_Order_Item__c = items[0].Id, Channel__c = 'mail', Status__c = 'received',
            Received_Date__c = Date.newInstance(2026, 11, 18)
        );
        insert new Store_Refund__c(
            Name = SEED_REFUND_KEY, External_Id__c = SEED_REFUND_KEY, Store_Order__c = order.Id,
            Store_Order_Item__c = items[1].Id, Amount__c = SECOND_ITEM_PRICE, Reason__c = 'wrong_item',
            Refund_Method__c = 'card', Return_Channel__c = 'mail', Status__c = 'completed',
            Refund_Date__c = Date.newInstance(2026, 11, 16), Issued_By__c = 'seed'
        );
        insert new Case(
            Store_Case_Id__c = CASE_KEY, Subject = 'Refund request', Status = 'New',
            ContactId = customers[0].Id, Store_Order__c = order.Id
        );
    }

    /**
     * @param customerKeys Store_Customer_Id__c values
     * @param doInsert Whether to insert
     * @return One Contact per key
     */
    public static List<Contact> createCustomers(List<String> customerKeys, Boolean doInsert) {
        List<Contact> customers = new List<Contact>();
        for (String key : customerKeys) {
            customers.add(new Contact(
                FirstName = 'Store',
                LastName = 'Customer ' + key,
                Email = key.toLowerCase() + '@example.invalid',
                Store_Customer_Id__c = key,
                Store_Tier__c = 'standard'
            ));
        }
        if (doInsert) {
            Database.DMLOptions options = new Database.DMLOptions();
            options.DuplicateRuleHeader.allowSave = true;
            Database.insert(customers, options);
        }
        return customers;
    }

    /**
     * @return A delivered online order paid by card
     */
    public static Store_Order__c createOrder(String key, Id customerId, Date placed, Decimal total, Boolean doInsert) {
        Store_Order__c order = new Store_Order__c(
            Name = key, External_Id__c = key, Customer__c = customerId, Channel__c = 'online',
            Payment_Method__c = 'card', Status__c = 'delivered', Placed_Date__c = placed,
            Delivered_Date__c = placed.addDays(3), Shipping_Fee__c = 5.99, Total__c = total
        );
        if (doInsert) {
            insert order;
        }
        return order;
    }

    /**
     * @return An unsaved order item with quantity 1
     */
    public static Store_Order_Item__c createItem(String key, Id orderId, String sku, String name, Decimal price) {
        return new Store_Order_Item__c(
            Name = key, External_Id__c = key, Store_Order__c = orderId, SKU__c = sku,
            Product_Name__c = name, Unit_Price__c = price, Quantity__c = 1
        );
    }
}
