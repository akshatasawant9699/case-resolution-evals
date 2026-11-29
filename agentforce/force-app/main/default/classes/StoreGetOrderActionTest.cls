@isTest
private class StoreGetOrderActionTest {

    @TestSetup
    static void setupTestData() {
        StoreTestDataFactory.createAgentUserWithScenario();
    }

    private static StoreGetOrderAction.Response getOrder(String orderId) {
        StoreGetOrderAction.Request req = new StoreGetOrderAction.Request();
        req.orderId = orderId;
        Test.startTest();
        List<StoreGetOrderAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreGetOrderAction.execute(new List<StoreGetOrderAction.Request>{ req });
        }
        Test.stopTest();
        Assert.areEqual(1, responses.size(), 'One response per request');
        return responses[0];
    }

    @isTest
    static void shouldReturnOrderWithChildren_WhenOrderExists() {
        StoreGetOrderAction.Response res = getOrder(StoreTestDataFactory.ORDER_KEY);

        Assert.isTrue(res.isSuccess, 'Lookup should succeed: ' + res.errorMessage);
        Map<String, Object> order = (Map<String, Object>) JSON.deserializeUntyped(res.orderJson);
        Assert.areEqual(StoreTestDataFactory.ORDER_KEY, order.get('id'), 'Order id should be the external id');
        Assert.areEqual(StoreTestDataFactory.CUSTOMER_KEY, order.get('customer_id'), 'customer_id should be the store customer id');
        Assert.areEqual('online', order.get('channel'), 'Channel should be the picklist API value');
        Assert.areEqual('2026-11-10', order.get('placed_at'), 'placed_at should be ISO formatted');
        Assert.areEqual(2, ((List<Object>) order.get('items')).size(), 'Both items should be returned');
        Assert.areEqual(1, ((List<Object>) order.get('returns')).size(), 'The return should be returned');
        Assert.areEqual(1, ((List<Object>) order.get('refunds')).size(), 'The seed refund should be returned');
    }

    @isTest
    static void shouldReturnItemIdOnReturn_WhenReturnHasItem() {
        StoreGetOrderAction.Response res = getOrder(StoreTestDataFactory.ORDER_KEY);

        Map<String, Object> order = (Map<String, Object>) JSON.deserializeUntyped(res.orderJson);
        Map<String, Object> itemReturn = (Map<String, Object>) ((List<Object>) order.get('returns'))[0];
        Assert.areEqual(StoreTestDataFactory.ITEM_KEY, itemReturn.get('item_id'), 'Return should name its item');
        Assert.areEqual('received', itemReturn.get('status'), 'Return status should be received');
    }

    @isTest
    static void shouldFail_WhenOrderNotFound() {
        StoreGetOrderAction.Response res = getOrder('ORD-NOPE');

        Assert.isFalse(res.isSuccess, 'Unknown order should fail');
        Assert.areEqual('Order ORD-NOPE not found.', res.errorMessage, 'Error should match v0 wording');
        Assert.areEqual('NOT_FOUND', res.errorType, 'Error type should be NOT_FOUND');
    }

    @isTest
    static void shouldFail_WhenOrderIdBlank() {
        StoreGetOrderAction.Response res = getOrder('  ');

        Assert.isFalse(res.isSuccess, 'Blank order id should fail');
        Assert.areEqual('NOT_FOUND', res.errorType, 'Error type should be NOT_FOUND');
    }

    @isTest
    static void shouldReturnEmptyList_WhenNoRequests() {
        Test.startTest();
        List<StoreGetOrderAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreGetOrderAction.execute(new List<StoreGetOrderAction.Request>());
        }
        Test.stopTest();

        Assert.areEqual(0, responses.size(), 'No requests should give no responses');
    }

    @isTest
    static void shouldAnswerEveryRequest_WhenBulk() {
        List<StoreGetOrderAction.Request> requests = new List<StoreGetOrderAction.Request>();
        for (Integer i = 0; i < 251; i++) {
            StoreGetOrderAction.Request req = new StoreGetOrderAction.Request();
            req.orderId = Math.mod(i, 2) == 0 ? StoreTestDataFactory.ORDER_KEY : StoreTestDataFactory.OTHER_ORDER_KEY;
            requests.add(req);
        }

        Test.startTest();
        List<StoreGetOrderAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreGetOrderAction.execute(requests);
        }
        Test.stopTest();

        Assert.areEqual(251, responses.size(), 'Every request should get a response');
        for (StoreGetOrderAction.Response res : responses) {
            Assert.isTrue(res.isSuccess, 'Every bulk lookup should succeed');
        }
    }
}
