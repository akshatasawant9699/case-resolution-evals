@isTest
private class StoreIssueRefundActionTest {

    @TestSetup
    static void setupTestData() {
        StoreTestDataFactory.createAgentUserWithScenario();
    }

    private static StoreIssueRefundAction.Request buildRequest(String orderId, Decimal amount, String itemId) {
        StoreIssueRefundAction.Request req = new StoreIssueRefundAction.Request();
        req.orderId = orderId;
        req.amount = amount;
        req.itemId = itemId;
        req.reason = 'changed_mind';
        req.refundMethod = 'card';
        req.returnChannel = 'mail';
        return req;
    }

    private static StoreIssueRefundAction.Response issue(StoreIssueRefundAction.Request req) {
        Test.startTest();
        List<StoreIssueRefundAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreIssueRefundAction.execute(new List<StoreIssueRefundAction.Request>{ req });
        }
        Test.stopTest();
        return responses[0];
    }

    @isTest
    static void shouldCreatePendingAgentRefund_WhenInputValid() {
        StoreIssueRefundAction.Response res = issue(buildRequest(StoreTestDataFactory.ORDER_KEY, 64, StoreTestDataFactory.ITEM_KEY));

        Assert.isTrue(res.isSuccess, 'Refund should be created: ' + res.errorMessage);
        Store_Refund__c refund = [
            SELECT External_Id__c, Amount__c, Status__c, Issued_By__c, Refund_Date__c, Store_Order_Item__r.External_Id__c
            FROM Store_Refund__c WHERE Issued_By__c = 'agent'
        ];
        Assert.areEqual('REF-A0001', refund.External_Id__c, 'First agent refund id');
        Assert.areEqual(64.00, refund.Amount__c, 'Amount should be stored');
        Assert.areEqual('pending', refund.Status__c, 'Agent refunds start pending');
        Assert.areEqual(StoreAgentUtil.REFERENCE_DATE, refund.Refund_Date__c, 'Refund date is the eval reference date');
        Assert.areEqual(StoreTestDataFactory.ITEM_KEY, refund.Store_Order_Item__r.External_Id__c, 'Item should be linked');
        Map<String, Object> created = (Map<String, Object>) JSON.deserializeUntyped(res.refundJson);
        Assert.areEqual('agent', created.get('created_by'), 'JSON should say the agent issued it');
    }

    @isTest
    static void shouldNotEnforcePolicy_WhenAmountExceedsTotal() {
        StoreIssueRefundAction.Response res = issue(buildRequest(StoreTestDataFactory.ORDER_KEY, 900, null));

        Assert.isTrue(res.isSuccess, 'v0 parity: no cap is enforced by the action');
    }

    @isTest
    static void shouldFail_WhenAmountNotPositive() {
        StoreIssueRefundAction.Response res = issue(buildRequest(StoreTestDataFactory.ORDER_KEY, 0, null));

        Assert.isFalse(res.isSuccess, 'Zero amount should fail');
        Assert.areEqual('Refund amount must be greater than zero.', res.errorMessage, 'Error should match v0 wording');
    }

    @isTest
    static void shouldFail_WhenOrderNotFound() {
        StoreIssueRefundAction.Response res = issue(buildRequest('ORD-NOPE', 10, null));

        Assert.areEqual('Order ORD-NOPE not found.', res.errorMessage, 'Error should match v0 wording');
    }

    @isTest
    static void shouldFail_WhenItemBelongsToAnotherOrder() {
        StoreIssueRefundAction.Response res = issue(buildRequest(StoreTestDataFactory.ORDER_KEY, 10, StoreTestDataFactory.OTHER_ITEM_KEY));

        Assert.areEqual(
            'Item ' + StoreTestDataFactory.OTHER_ITEM_KEY + ' is not part of order ' + StoreTestDataFactory.ORDER_KEY + '.',
            res.errorMessage, 'Error should match v0 wording'
        );
    }

    @isTest
    static void shouldFail_WhenRefundMethodUnknown() {
        StoreIssueRefundAction.Request req = buildRequest(StoreTestDataFactory.ORDER_KEY, 10, null);
        req.refundMethod = 'cash';

        StoreIssueRefundAction.Response res = issue(req);

        Assert.isTrue(res.errorMessage.startsWith('refund_method must be one of'), 'Unknown method should be rejected');
    }

    @isTest
    static void shouldFail_WhenReturnChannelUnknown() {
        StoreIssueRefundAction.Request req = buildRequest(StoreTestDataFactory.ORDER_KEY, 10, null);
        req.returnChannel = 'drone';

        StoreIssueRefundAction.Response res = issue(req);

        Assert.isTrue(res.errorMessage.startsWith('return_channel must be one of'), 'Unknown channel should be rejected');
    }

    @isTest
    static void shouldFail_WhenReasonBlank() {
        StoreIssueRefundAction.Request req = buildRequest(StoreTestDataFactory.ORDER_KEY, 10, null);
        req.reason = ' ';

        StoreIssueRefundAction.Response res = issue(req);

        Assert.areEqual('reason must not be empty.', res.errorMessage, 'Blank reason should be rejected');
    }

    @isTest
    static void shouldNumberRefundsSequentially_WhenBulk() {
        List<StoreIssueRefundAction.Request> requests = new List<StoreIssueRefundAction.Request>();
        for (Integer i = 0; i < 251; i++) {
            requests.add(buildRequest(StoreTestDataFactory.ORDER_KEY, 1, null));
        }

        Test.startTest();
        List<StoreIssueRefundAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreIssueRefundAction.execute(requests);
        }
        Test.stopTest();

        Assert.areEqual(251, responses.size(), 'Every request should get a response');
        Assert.areEqual(251, [SELECT COUNT() FROM Store_Refund__c WHERE Issued_By__c = 'agent'], 'All refunds created');
        Assert.areEqual(1, [SELECT COUNT() FROM Store_Refund__c WHERE External_Id__c = 'REF-A0251'], 'Ids are sequential');
    }

    @isTest
    static void shouldReturnEmptyList_WhenNoRequests() {
        Test.startTest();
        List<StoreIssueRefundAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreIssueRefundAction.execute(null);
        }
        Test.stopTest();

        Assert.areEqual(0, responses.size(), 'Null requests should give no responses');
    }
}
