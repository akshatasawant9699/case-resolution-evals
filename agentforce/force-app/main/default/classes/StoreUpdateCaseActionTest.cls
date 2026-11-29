@isTest
private class StoreUpdateCaseActionTest {

    @TestSetup
    static void setupTestData() {
        StoreTestDataFactory.createAgentUserWithScenario();
    }

    private static StoreUpdateCaseAction.Response updateCase(String caseId, String status) {
        StoreUpdateCaseAction.Request req = new StoreUpdateCaseAction.Request();
        req.caseId = caseId;
        req.status = status;
        Test.startTest();
        List<StoreUpdateCaseAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreUpdateCaseAction.execute(new List<StoreUpdateCaseAction.Request>{ req });
        }
        Test.stopTest();
        return responses[0];
    }

    @isTest
    static void shouldSetEscalated_WhenStatusEscalated() {
        StoreUpdateCaseAction.Response res = updateCase(StoreTestDataFactory.CASE_KEY, 'escalated');

        Assert.isTrue(res.isSuccess, 'Update should succeed: ' + res.errorMessage);
        Case updated = [SELECT Status FROM Case WHERE Store_Case_Id__c = :StoreTestDataFactory.CASE_KEY];
        Assert.areEqual('Escalated', updated.Status, 'escalated maps to Escalated');
        Map<String, Object> caseJson = (Map<String, Object>) JSON.deserializeUntyped(res.caseJson);
        Assert.areEqual('escalated', caseJson.get('status'), 'JSON uses the v0 status');
        Assert.areEqual(StoreTestDataFactory.ORDER_KEY, caseJson.get('order_id'), 'JSON names the order');
    }

    @isTest
    static void shouldSetClosed_WhenStatusResolved() {
        updateCase(StoreTestDataFactory.CASE_KEY, 'Resolved');

        Case updated = [SELECT Status FROM Case WHERE Store_Case_Id__c = :StoreTestDataFactory.CASE_KEY];
        Assert.areEqual('Closed', updated.Status, 'resolved maps to Closed, case-insensitively');
    }

    @isTest
    static void shouldFail_WhenStatusUnknown() {
        StoreUpdateCaseAction.Response res = updateCase(StoreTestDataFactory.CASE_KEY, 'archived');

        Assert.isFalse(res.isSuccess, 'Unknown status should fail');
        Assert.areEqual('INVALID_INPUT', res.errorType, 'Error type should be INVALID_INPUT');
    }

    @isTest
    static void shouldFail_WhenCaseNotFound() {
        StoreUpdateCaseAction.Response res = updateCase('CASE-NOPE', 'resolved');

        Assert.areEqual('Case CASE-NOPE not found.', res.errorMessage, 'Error should match v0 wording');
    }

    @isTest
    static void shouldReturnEmptyList_WhenNoRequests() {
        Test.startTest();
        List<StoreUpdateCaseAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreUpdateCaseAction.execute(null);
        }
        Test.stopTest();

        Assert.areEqual(0, responses.size(), 'Null requests should give no responses');
    }
}
