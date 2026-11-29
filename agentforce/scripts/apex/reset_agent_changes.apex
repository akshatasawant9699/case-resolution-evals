// Undo what the agent did during testing: delete agent-issued refunds (REF-A*) and the
// notes (CaseComments) on store cases. Case statuses are restored by re-running load.sh.
// Touches only Store_* data and cases that have Store_Case_Id__c.
List<Store_Refund__c> agentRefunds = [SELECT Id FROM Store_Refund__c WHERE Issued_By__c = 'agent'];
List<CaseComment> notes = [SELECT Id FROM CaseComment WHERE Parent.Store_Case_Id__c != null];
delete agentRefunds;
delete notes;
System.debug(LoggingLevel.ERROR, 'RESET deleted ' + agentRefunds.size() + ' agent refunds and ' + notes.size() + ' case notes');
