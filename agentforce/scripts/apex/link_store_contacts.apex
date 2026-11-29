// Make the store customers visible to the agent user. Contact sharing is "Controlled by Parent",
// so a Contact with no Account is private to its owner. This puts every store contact
// (Store_Customer_Id__c set) under one Account, "Home Goods Store Customers". Accounts are
// public read/write in this org, so the agent user can then read the contacts.
// Idempotent: creates the Account once and touches only store contacts that have no Account.
String accountName = 'Home Goods Store Customers';
List<Account> accounts = [SELECT Id FROM Account WHERE Name = :accountName ORDER BY CreatedDate LIMIT 1];
Account storeAccount;
if (accounts.isEmpty()) {
    storeAccount = new Account(Name = accountName, Description = 'Parent of the refund-agent eval customers (Contacts with Store_Customer_Id__c).');
    Database.DMLOptions options = new Database.DMLOptions();
    options.DuplicateRuleHeader.allowSave = true;
    Database.insert(storeAccount, options);
} else {
    storeAccount = accounts[0];
}
List<Contact> contacts = [SELECT Id FROM Contact WHERE Store_Customer_Id__c != null AND AccountId = null];
for (Contact c : contacts) {
    c.AccountId = storeAccount.Id;
}
Database.DMLOptions contactOptions = new Database.DMLOptions();
contactOptions.DuplicateRuleHeader.allowSave = true;
Database.update(contacts, contactOptions);
System.debug(LoggingLevel.ERROR, 'LINKED ' + contacts.size() + ' store contacts to ' + accountName);
