@IsTest
public with sharing class FactoryDataIntegrationTest {
	@TestSetup
	public static void makeData() {
		TestFactorySObject sobjectFactory = TestFactorySObject.getInstance();

		Account_Group__c accountGroup = new Account_Group__c(
			Name = 'Factory Test Account Group'
		);
		insert accountGroup;
		Account newAccount = (Account)sobjectFactory.createSObject(
			new Account(
				Account_Group__c = accountGroup.Id,
				CNPJ__c = '12.345.678/0001-96'
			)
		);
		insert newAccount;

		Product_Hierarchy__c hierarchy = new Product_Hierarchy__c(
			Name = 'Factory Test Hierarchy'
		);
		insert hierarchy;
		Product2 newProduct = (Product2)sobjectFactory.createSObject(
			new Product2(Product_Hierarchy__c = hierarchy.Id)
		);
		insert newProduct;

		PricebookEntry newPricebookEntry = (PricebookEntry)sobjectFactory.createSObject(
			new PricebookEntry(product2Id = newProduct.Id, Pricebook2Id = Test.getStandardPricebookId())
		);
		insert newPricebookEntry;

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
			Name = 'Factory Test Address',
			Street_Address__c = 'Rua Teste, 123',
			City__c = city.Id,
			CEP__c = '12345-678',
			District__c = 'Centro',
			Account__c = newAccount.Id,
			ExternalId__c = 'ADDRESS-FACTORY-1'
		);
		insert address;
		Payment_Term__c paymentTerm = new Payment_Term__c(
			Name = 'Factory Test Payment Term',
			ExternalId__c = 'PAYMENT-FACTORY-1'
		);
		insert paymentTerm;

		Order newOrder = (Order)sobjectFactory.createSObject(
			new Order(
				AccountId = newAccount.Id,
				Account_Address__c = address.Id,
				Payment_Term__c = paymentTerm.Id,
				Pricebook2Id = Test.getStandardPricebookId(),
				ExternalId__c = 'Class Test'
			)
		);
		insert newOrder;

		OrderItem newOrderItem = (OrderItem)sobjectFactory.createSObject(
			new OrderItem(OrderId = newOrder.Id, Product2Id = newProduct.Id, PricebookEntryId = newPricebookEntry.Id)
		);
		insert newOrderItem;
	}

	@IsTest
	public static void convertSObjectErrorTest() {
		List<DataIntegrationFields.OrderINData> orderRequestList = fillOrderINDataListError();
		List<DataIntegrationFields.ResponseParent> responseList = new List<DataIntegrationFields.ResponseParent>();
		List<Order> orderToUpsertList = new List<Order>();

		Test.startTest();
			FactoryDataIntegration.convertSObject(
				new Order(),
				'IN',
				orderRequestList,
				responseList,
				orderToUpsertList,
				new List<String>{ orderRequestList[0].externalId }
			);
		Test.stopTest();
	}

	@IsTest
	public static void validateObjectChildErrorTest() {
		List<DataIntegrationFields.OrderItemINData> orderItemRequestList = fillOrderItemINDataListError();
		Map<String, List<DataIntegrationFields.Response>> responseMap = new Map<String, List<DataIntegrationFields.Response>>();
		List<OrderItem> orderItemToUpsertList = new List<OrderItem>();

		Test.startTest();
			FactoryDataIntegration.convertSObjectChild(new OrderItem(), 'IN', orderItemRequestList, responseMap, orderItemToUpsertList);
		Test.stopTest();
	}

	@IsTest
	public static void testFactoryCreatesUserDefaults() {
		User userRecord = (User) TestFactorySObject.getInstance().createSObject(
			new User()
		);

		System.assertNotEquals(null, userRecord.Username);
		System.assertNotEquals(null, userRecord.LastName);
	}

	public static List<DataIntegrationFields.OrderINData> fillOrderINDataListError() {
		Order order = [SELECT Id, ExternalId__c, EffectiveDate, Status, AccountId, Pricebook2Id FROM Order LIMIT 1];

		DataIntegrationFields.OrderINData orderINData = fillOrderINData(order);
		DataIntegrationFields.OrderINData orderINDataWithId = fillOrderINData(order);
		orderINDataWithId.id = order.Id;

		List<DataIntegrationFields.OrderINData> orderRequest = new List<DataIntegrationFields.OrderINData>{ orderINData, orderINDataWithId };

		return orderRequest;
	}

	public static List<DataIntegrationFields.OrderItemINData> fillOrderItemINDataListError() {
		OrderItem orderItem = [SELECT Id, ExternalId__c, Quantity, UnitPrice, OrderId, Product2Id, PricebookEntryId FROM OrderItem LIMIT 1];

		List<DataIntegrationFields.OrderItemINData> orderItemRequest = new List<DataIntegrationFields.OrderItemINData>{
			fillOrderItemINData(orderItem)
		};

		return orderItemRequest;
	}

	public static DataIntegrationFields.OrderINData fillOrderINData(Order order) {
		DataIntegrationFields.OrderINData orderINData = new DataIntegrationFields.OrderINData();

		orderINData.externalId = order.ExternalId__c;
		//orderINData.effectiveDate = order.EffectiveDate;
		orderINData.status = order.Status;
		orderINData.accountExternalId = order.AccountId;
		orderINData.pricebook2ExternalId = order.Pricebook2Id;
		orderINData.orderItemList = new List<DataIntegrationFields.OrderItemINData>();

		return orderINData;
	}

	public static DataIntegrationFields.OrderItemINData fillOrderItemINData(OrderItem orderItem) {
		DataIntegrationFields.OrderItemINData orderItemINData = new DataIntegrationFields.OrderItemINData();

		//orderItemINData.externalId = orderItem.ExternalId__c;
		orderItemINData.quantity = orderItem.Quantity;
		orderItemINData.unitPrice = orderItem.UnitPrice;
		orderItemINData.orderExternalId = orderItem.OrderId;
		orderItemINData.productExternalId = orderItem.Product2Id;

		return orderItemINData;
	}
}
