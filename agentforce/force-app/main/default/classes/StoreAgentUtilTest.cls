@isTest
private class StoreAgentUtilTest {

    @isTest
    static void shouldMapSalesforceStatusBack_WhenKnown() {
        Assert.areEqual('pending', StoreAgentUtil.toV0CaseStatus('On Hold'), 'On Hold maps to pending');
        Assert.areEqual('open', StoreAgentUtil.toV0CaseStatus('New'), 'New maps to open');
    }

    @isTest
    static void shouldKeepRawStatus_WhenUnmapped() {
        Assert.areEqual('Working', StoreAgentUtil.toV0CaseStatus('Working'), 'Unmapped status passes through');
    }

    @isTest
    static void shouldPadRefundId_WhenFormatting() {
        Assert.areEqual('REF-A0001', StoreAgentUtil.nextAgentRefundId(0), 'First id');
        Assert.areEqual('REF-A0001', StoreAgentUtil.nextAgentRefundId(null), 'Null count treated as zero');
        Assert.areEqual('REF-A0042', StoreAgentUtil.nextAgentRefundId(41), 'Padded to four digits');
    }

    @isTest
    static void shouldReturnNull_WhenDateNull() {
        Assert.isNull(StoreAgentUtil.toIso(null), 'Null date gives null');
    }
}
