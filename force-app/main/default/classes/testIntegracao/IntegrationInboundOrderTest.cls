@IsTest
public with sharing class IntegrationInboundOrderTest {
	@TestSetup
	static void makeData() {
		Account_Group__c accountGroup = new Account_Group__c(
			Name = 'Integration Account Group'
		);
		insert accountGroup;
		Account accountRecord = new Account(
			Name = 'Account Integration Test',
			ExternalId__c = 'ACCOUNT-IN-1',
			Account_Group__c = accountGroup.Id,
			CNPJ__c = '12.345.678/0001-95'
		);
		insert accountRecord;

		Country__c country = new Country__c(Name = 'Brasil');
		insert country;
		State__c state = new State__c(
			Name = 'São Paulo',
			Country__c = country.Id,
			Sigla__c = 'SP'
		);
		insert state;
		City__c city = new City__c(
			Name = 'São Paulo',
			State__c = state.Id,
			IBGE_Code__c = 3550308
		);
		insert city;

		insert new Account_Address__c(
			Name = 'Integration Address',
			Street_Address__c = 'Rua Teste, 123',
			City__c = city.Id,
			CEP__c = '12345-678',
			District__c = 'Centro',
			Account__c = accountRecord.Id,
			ExternalId__c = 'ADDRESS-IN-1'
		);
		insert new Payment_Term__c(
			Name = 'Integration Payment Term',
			ExternalId__c = 'PAYMENT-IN-1'
		);
		insert new Distribution_Center__c(
			Name = 'Integration Distribution Center',
			ExternalId__c = 'DC-IN-1'
		);

		Product_Hierarchy__c hierarchy = new Product_Hierarchy__c(
			Name = 'Integration Hierarchy'
		);
		insert hierarchy;
		Product2 product = new Product2(
			Name = 'Integration Product',
			ExternalId__c = 'PRODUCT-IN-1',
			Product_Hierarchy__c = hierarchy.Id,
			IsActive = true
		);
		insert product;

		Id standardPricebookId = Test.getStandardPricebookId();
		insert new PricebookEntry(
			Pricebook2Id = standardPricebookId,
			Product2Id = product.Id,
			UnitPrice = 100,
			IsActive = true
		);
		TestFactorySObject factory = TestFactorySObject.getInstance();
		Pricebook2 pricebook = (Pricebook2) factory.createSObject(
			new Pricebook2(Name = 'Integration Pricebook')
		);
		pricebook.ExternalId__c = 'PRICEBOOK-IN-1';
		insert pricebook;
		insert new PricebookEntry(
			Pricebook2Id = pricebook.Id,
			Product2Id = product.Id,
			UnitPrice = 100,
			IsActive = true
		);
	}

	@IsTest
	static void receivesAndUpsertsOrderAndItems() {
		setRestRequest(TestUtility.getBody());

		Test.startTest();
		IntegrationInboundOrder.doPost();
		Test.stopTest();

		System.assertEquals(200, RestContext.response.statusCode);
		System.assertEquals(
			1,
			[SELECT COUNT() FROM Order WHERE ExternalId__c = 'ORDER-IN-1']
		);
		System.assertEquals(
			1,
			[SELECT COUNT() FROM OrderItem WHERE ExternalId__c = 'ITEM-IN-1']
		);

		setRestRequest(TestUtility.getBody());
		IntegrationInboundOrder.doPost();
		System.assertEquals(
			1,
			[SELECT COUNT() FROM Order WHERE ExternalId__c = 'ORDER-IN-1']
		);
		System.assertEquals(
			1,
			[SELECT COUNT() FROM OrderItem WHERE ExternalId__c = 'ITEM-IN-1']
		);
	}

	@IsTest
	static void rejectsMalformedRequest() {
		setRestRequest('{not valid json');

		Test.startTest();
		IntegrationInboundOrder.doPost();
		Test.stopTest();

		System.assertEquals(400, RestContext.response.statusCode);
		System.assertEquals(
			1,
			[
				SELECT COUNT()
				FROM Integration_Log__c
				WHERE Status__c = 'Inbound - 400 - Error'
			]
		);
	}

	private static void setRestRequest(String body) {
		RestRequest request = new RestRequest();
		request.requestURI = '/services/apexrest/upsertOrder';
		request.httpMethod = 'POST';
		request.requestBody = Blob.valueOf(body);
		RestContext.request = request;
		RestContext.response = new RestResponse();
	}
}
