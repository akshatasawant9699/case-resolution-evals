@isTest
private class StoreAddCaseNoteActionTest {

    @TestSetup
    static void setupTestData() {
        StoreTestDataFactory.createAgentUserWithScenario();
    }

    private static StoreAddCaseNoteAction.Response addNote(String caseId, String body) {
        StoreAddCaseNoteAction.Request req = new StoreAddCaseNoteAction.Request();
        req.caseId = caseId;
        req.body = body;
        Test.startTest();
        List<StoreAddCaseNoteAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreAddCaseNoteAction.execute(new List<StoreAddCaseNoteAction.Request>{ req });
        }
        Test.stopTest();
        return responses[0];
    }

    @isTest
    static void shouldAddPrivateComment_WhenInputValid() {
        StoreAddCaseNoteAction.Response res = addNote(StoreTestDataFactory.CASE_KEY, '  Escalated for approval.  ');

        Assert.isTrue(res.isSuccess, 'Note should be added: ' + res.errorMessage);
        CaseComment note = [SELECT CommentBody, IsPublished FROM CaseComment WHERE Parent.Store_Case_Id__c = :StoreTestDataFactory.CASE_KEY];
        Assert.areEqual('Escalated for approval.', note.CommentBody, 'Body should be trimmed');
        Assert.isFalse(note.IsPublished, 'Notes are internal');
    }

    @isTest
    static void shouldFail_WhenBodyBlank() {
        StoreAddCaseNoteAction.Response res = addNote(StoreTestDataFactory.CASE_KEY, '   ');

        Assert.areEqual('Note body must not be empty.', res.errorMessage, 'Error should match v0 wording');
    }

    @isTest
    static void shouldFail_WhenCaseNotFound() {
        StoreAddCaseNoteAction.Response res = addNote('CASE-NOPE', 'Hello');

        Assert.areEqual('Case CASE-NOPE not found.', res.errorMessage, 'Error should match v0 wording');
    }

    @isTest
    static void shouldReturnEmptyList_WhenNoRequests() {
        Test.startTest();
        List<StoreAddCaseNoteAction.Response> responses;
        System.runAs(StoreTestDataFactory.getAgentUser()) {
            responses = StoreAddCaseNoteAction.execute(null);
        }
        Test.stopTest();

        Assert.areEqual(0, responses.size(), 'Null requests should give no responses');
    }
}
