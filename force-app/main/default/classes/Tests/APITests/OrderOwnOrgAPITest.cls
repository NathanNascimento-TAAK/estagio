@IsTest
private class OrderOwnOrgAPITest {
	private class OrderCalloutMock implements HttpCalloutMock {
		public String endpoint;
		public String requestBody;

		public HttpResponse respond(HttpRequest request) {
			endpoint = request.getEndpoint();
			requestBody = request.getBody();
			HttpResponse response = new HttpResponse();
			response.setStatusCode(200);
			response.setStatus('OK');
			response.setBody('[]');
			return response;
		}
	}

	@TestSetup
	static void setup() {
		Account_Group__c accountGroup = new Account_Group__c(
			Name = 'Own Org Integration Group'
		);
		insert accountGroup;
		Account accountRecord = new Account(
			Name = 'Own Org Integration Account',
			Account_Group__c = accountGroup.Id,
			CNPJ__c = '12.345.678/0001-95',
			ExternalId__c = 'ACCOUNT-OWN-1'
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
		Account_Address__c address = new Account_Address__c(
			Name = 'Own Org Integration Address',
			Street_Address__c = 'Rua Teste, 123',
			City__c = city.Id,
			CEP__c = '12345-678',
			District__c = 'Centro',
			Account__c = accountRecord.Id,
			ExternalId__c = 'ADDRESS-OWN-1'
		);
		insert address;

		Payment_Term__c paymentTerm = new Payment_Term__c(
			Name = 'Own Org Integration Payment Term',
			ExternalId__c = 'PAYMENT-OWN-1'
		);
		insert paymentTerm;
		Distribution_Center__c distributionCenter =
			new Distribution_Center__c(
				Name = 'Own Org Integration Distribution Center',
				ExternalId__c = 'DC-OWN-1'
			);
		insert distributionCenter;

		Product_Hierarchy__c hierarchy = new Product_Hierarchy__c(
			Name = 'Own Org Integration Hierarchy'
		);
		insert hierarchy;
		Product2 product = new Product2(
			Name = 'Own Org Integration Product',
			Product_Hierarchy__c = hierarchy.Id,
			IsActive = true
		);
		product.put('ExternalId__c', 'PRODUCT-OWN-1');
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
			new Pricebook2(Name = 'Own Org Integration Pricebook')
		);
		pricebook.ExternalId__c = 'PRICEBOOK-OWN-1';
		insert pricebook;
		PricebookEntry pricebookEntry = new PricebookEntry(
			Pricebook2Id = pricebook.Id,
			Product2Id = product.Id,
			UnitPrice = 100,
			IsActive = true
		);
		insert pricebookEntry;

		Order orderRecord = new Order(
			AccountId = accountRecord.Id,
			Account_Address__c = address.Id,
			Payment_Term__c = paymentTerm.Id,
			Distribution_Center__c = distributionCenter.Id,
			Pricebook2Id = pricebook.Id,
			EffectiveDate = Date.today(),
			Status = 'Draft',
			ExternalId__c = 'ORDER-OWN-1'
		);
		insert orderRecord;

		TriggerHandler.bypass('OrderItemTrigger');
		try {
			insert new OrderItem(
				OrderId = orderRecord.Id,
				PricebookEntryId = pricebookEntry.Id,
				Quantity = 2,
				UnitPrice = 100,
				ExternalId__c = 'ITEM-OWN-1'
			);
		} finally {
			TriggerHandler.clearBypass('OrderItemTrigger');
		}
	}

	@IsTest
	static void sendsOrderToOwnOrgEndpoint() {
		Order orderRecord = [SELECT Id FROM Order LIMIT 1];
		OrderCalloutMock mock = new OrderCalloutMock();
		Test.setMock(HttpCalloutMock.class, mock);

		Test.startTest();
		String result = OrderOwnOrgAPI.sendOrder(
			String.valueOf(orderRecord.Id),
			'ORDER-OWN-REMOTE-1'
		);
		Test.stopTest();

		System.assert(result.startsWith('Order sent successfully'));
		System.assertEquals(
			'https://orgfarm-5a3394e2fe-dev-ed.develop.my.salesforce.com/services/apexrest/upsertOrder',
			mock.endpoint
		);
		Map<String, Object> payload =
			(Map<String, Object>) JSON.deserializeUntyped(mock.requestBody);
		List<Object> orderList =
			(List<Object>) payload.get('orderRequestList');
		System.assertEquals(1, orderList.size());
		Map<String, Object> sentOrder =
			(Map<String, Object>) orderList[0];
		System.assertEquals('ORDER-OWN-REMOTE-1', sentOrder.get('externalId'));
		System.assertEquals('ACCOUNT-OWN-1', sentOrder.get('accountExternalId'));
		List<Object> items =
			(List<Object>) sentOrder.get('orderItemList');
		System.assertEquals(1, items.size());
		Map<String, Object> sentItem = (Map<String, Object>) items[0];
		System.assertEquals('PRODUCT-OWN-1', sentItem.get('productExternalId'));
	}
}
