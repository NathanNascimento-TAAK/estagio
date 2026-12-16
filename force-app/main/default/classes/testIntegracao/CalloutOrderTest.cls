@IsTest
public with sharing class CalloutOrderTest {
	private class SuccessfulCalloutMock implements HttpCalloutMock {
		public String requestBody;

		public HttpResponse respond(HttpRequest request) {
			requestBody = request.getBody();
			HttpResponse response = new HttpResponse();
			response.setStatusCode(201);
			response.setStatus('Created');
			response.setHeader('Content-Type', 'application/json');
			response.setBody(TestUtility.getBodyResponse());
			return response;
		}
	}

	@TestSetup
	static void makeData() {
		Account_Group__c accountGroup = new Account_Group__c(
			Name = 'Integration Account Group'
		);
		insert accountGroup;
		Account accountRecord = new Account(
			Name = 'Account Integration Test',
			ExternalId__c = 'ACCOUNT-OUT-1',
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

		Account_Address__c address = new Account_Address__c(
			Name = 'Integration Address',
			Street_Address__c = 'Rua Teste, 123',
			City__c = city.Id,
			CEP__c = '12345-678',
			District__c = 'Centro',
			Account__c = accountRecord.Id,
			ExternalId__c = 'ADDRESS-OUT-1'
		);
		insert address;

		Payment_Term__c paymentTerm = new Payment_Term__c(
			Name = 'Integration Payment Term',
			ExternalId__c = 'PAYMENT-OUT-1'
		);
		insert paymentTerm;

		Distribution_Center__c distributionCenter =
			new Distribution_Center__c(
				Name = 'Integration Distribution Center',
				ExternalId__c = 'DC-OUT-1'
			);
		insert distributionCenter;

		Product_Hierarchy__c hierarchy = new Product_Hierarchy__c(
			Name = 'Integration Hierarchy'
		);
		insert hierarchy;
		Product2 product = new Product2(
			Name = 'Integration Product',
			ExternalId = 'PRODUCT-OUT-1',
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
		pricebook.ExternalId__c = 'PRICEBOOK-OUT-1';
		insert pricebook;
		PricebookEntry pricebookEntry = new PricebookEntry(
			Pricebook2Id = pricebook.Id,
			Product2Id = product.Id,
			UnitPrice = 100,
			IsActive = true
		);
		insert pricebookEntry;

		List<Order> orders = new List<Order>();
		for (Integer index = 1; index <= 2; index++) {
			orders.add(new Order(
				AccountId = accountRecord.Id,
				Account_Address__c = address.Id,
				Payment_Term__c = paymentTerm.Id,
				Distribution_Center__c = distributionCenter.Id,
				Pricebook2Id = pricebook.Id,
				EffectiveDate = Date.today(),
				Status = 'Draft',
				ExternalId__c = 'ORDER-OUT-' + index
			));
		}
		insert orders;

		List<OrderItem> items = new List<OrderItem>();
		Integer itemNumber = 1;
		for (Order orderRecord : orders) {
			for (Integer index = 0; index < 2; index++) {
				items.add(new OrderItem(
					OrderId = orderRecord.Id,
					PricebookEntryId = pricebookEntry.Id,
					Quantity = 2,
					UnitPrice = 100,
					ExternalId__c = 'ITEM-OUT-' + itemNumber
				));
				itemNumber++;
			}
		}
		TriggerHandler.bypass('OrderItemTrigger');
		try {
			insert items;
		} finally {
			TriggerHandler.clearBypass('OrderItemTrigger');
		}
	}

	@IsTest
	static void sendsOrdersAndReceivesSuccessResponse() {
		List<String> orderIds = new List<String>();
		for (Order orderRecord : [SELECT Id FROM Order]) {
			orderIds.add(orderRecord.Id);
		}
		SuccessfulCalloutMock mock = new SuccessfulCalloutMock();
		Test.setMock(HttpCalloutMock.class, mock);

		Test.startTest();
		DataIntegrationFields.CalloutResponse result =
			CalloutOrder.executeCalloutOrder(orderIds);
		Test.stopTest();

		System.assertEquals(false, result.hasError);
		Map<String, Object> sentPayload =
			(Map<String, Object>) JSON.deserializeUntyped(mock.requestBody);
		List<Object> sentOrders =
			(List<Object>) sentPayload.get('orderRequestList');
		System.assertEquals(2, sentOrders.size());
		Map<String, Object> firstOrder =
			(Map<String, Object>) sentOrders[0];
		System.assertEquals(
			'ACCOUNT-OUT-1',
			firstOrder.get('accountExternalId')
		);
		System.assertEquals(
			'PAYMENT-OUT-1',
			firstOrder.get('paymentTermExternalId')
		);
	}

	@IsTest
	static void returnsSuccessfulIntegrationStatusResponse() {
		HttpResponse response = new HttpResponse();
		response.setStatusCode(201);
		response.setBody(
			'{"SalesforceId":"750c2424-e0dd-457b-bb9e-06b16c35b8d7",' +
			'"StatusCode":200,"Status":"Sucesso","ErrorMessage":""}'
		);

		DataIntegrationFields.CalloutResponse result =
			CalloutOrder.fillCalloutResponse(response);

		System.assertEquals(false, result.hasError);
		System.assertEquals(
			'750c2424-e0dd-457b-bb9e-06b16c35b8d7',
			result.salesforceId
		);
		System.assertEquals(200, result.statusCode);
		System.assertEquals('Sucesso', result.status);
		System.assertEquals('', result.errorMessage);
	}

	@IsTest
	static void rejectsUnexpectedObjectResponse() {
		HttpResponse response = new HttpResponse();
		response.setStatusCode(201);
		response.setBody('{"success":true}');

		DataIntegrationFields.CalloutResponse result =
			CalloutOrder.fillCalloutResponse(response);

		System.assertEquals(true, result.hasError);
		System.assert(
			result.errorMessage.contains('expected integration status fields')
		);
	}

	@IsTest
	static void returnsFailureForHttpError() {
		List<String> orderIds = new List<String>();
		for (Order orderRecord : [SELECT Id FROM Order]) {
			orderIds.add(orderRecord.Id);
		}
		Test.setMock(
			HttpCalloutMock.class,
			new MockHttpResponse(
				false,
				TestUtility.getBodyResponse(),
				'{"error":"Remote org rejected the request"}'
			)
		);

		Test.startTest();
		DataIntegrationFields.CalloutResponse result =
			CalloutOrder.executeCalloutOrder(orderIds);
		Test.stopTest();

		System.assertEquals(true, result.hasError);
		System.assert(result.errorMessage.contains('500'));
	}

	@IsTest
	static void rejectsEmptyOrderList() {
		DataIntegrationFields.CalloutResponse result =
			CalloutOrder.executeCalloutOrder(new List<String>());
		System.assertEquals(true, result.hasError);
	}

	@IsTest
	static void returnsFailureWhenNoOrdersMatchIds() {
		Id accountId = [SELECT Id FROM Account LIMIT 1].Id;

		Test.startTest();
		DataIntegrationFields.CalloutResponse result =
			CalloutOrder.executeCalloutOrder(
				new List<String>{ String.valueOf(accountId) }
			);
		Test.stopTest();

		System.assertEquals(true, result.hasError);
		System.assert(result.errorMessage.contains('Nenhum Order encontrado'));
	}
}
