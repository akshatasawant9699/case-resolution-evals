@isTest
private class StoreListOrdersActionTest {

    @TestSetup
    static void setupTestData() {
        StoreTestDataFactory.createAgentUserWithScenario();
    }

    private static StoreListOrdersAction.Response listOrders(String customerId) {
        StoreListOrdersAction.Request req = new StoreListOrdersAction.Request();
        req.customerId = customerId;
        Test.startTest();
        List<StoreListOrdersAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreListOrdersAction.execute(new List<StoreListOrdersAction.Request>{ req });
        }
        Test.stopTest();
        return responses[0];
    }

    @isTest
    static void shouldListOrdersNewestFirst_WhenCustomerHasOrders() {
        StoreListOrdersAction.Response res = listOrders(StoreTestDataFactory.CUSTOMER_KEY);

        Assert.isTrue(res.isSuccess, 'Listing should succeed: ' + res.errorMessage);
        List<Object> orders = (List<Object>) JSON.deserializeUntyped(res.ordersJson);
        Assert.areEqual(2, orders.size(), 'Customer has two orders');
        Assert.areEqual(StoreTestDataFactory.OTHER_ORDER_KEY, ((Map<String, Object>) orders[0]).get('id'), 'Newest order first');
        Assert.areEqual(StoreTestDataFactory.ORDER_KEY, ((Map<String, Object>) orders[1]).get('id'), 'Oldest order last');
    }

    @isTest
    static void shouldReturnEmptyArray_WhenCustomerHasNoOrders() {
        StoreListOrdersAction.Response res = listOrders(StoreTestDataFactory.OTHER_CUSTOMER_KEY);

        Assert.isTrue(res.isSuccess, 'Known customer without orders should succeed');
        Assert.areEqual('[]', res.ordersJson, 'Should be an empty JSON array');
    }

    @isTest
    static void shouldFail_WhenCustomerNotFound() {
        StoreListOrdersAction.Response res = listOrders('CUS-NOPE');

        Assert.isFalse(res.isSuccess, 'Unknown customer should fail');
        Assert.areEqual('Customer CUS-NOPE not found.', res.errorMessage, 'Error should match v0 wording');
    }

    @isTest
    static void shouldReturnEmptyList_WhenNoRequests() {
        Test.startTest();
        List<StoreListOrdersAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreListOrdersAction.execute(null);
        }
        Test.stopTest();

        Assert.areEqual(0, responses.size(), 'Null requests should give no responses');
    }
}
