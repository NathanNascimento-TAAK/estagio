public with sharing class TestUtility {
	public static String getBody() {
		DataIntegrationFields.OrderParameters orderData =
			new DataIntegrationFields.OrderParameters();
		orderData.externalId = 'ORDER-IN-1';
		orderData.status = 'Draft';
		orderData.effectiveDate = Date.newInstance(2030, 7, 21);
		orderData.deliveryDate = Datetime.newInstanceGmt(
			2030,
			7,
			24,
			12,
			0,
			0
		);
		orderData.accountExternalId = 'ACCOUNT-IN-1';
		orderData.accountAddressExternalId = 'ADDRESS-IN-1';
		orderData.paymentTermExternalId = 'PAYMENT-IN-1';
		orderData.distributionCenterExternalId = 'DC-IN-1';
		orderData.pricebook2ExternalId = 'PRICEBOOK-IN-1';

		DataIntegrationFields.OrderItemParameters itemData =
			new DataIntegrationFields.OrderItemParameters();
		itemData.externalId = 'ITEM-IN-1';
		itemData.quantity = 3;
		itemData.unitPrice = 125;
		itemData.orderExternalId = 'ORDER-IN-1';
		itemData.productExternalId = 'PRODUCT-IN-1';
		orderData.orderItemList.add(itemData);

		return JSON.serialize(
			new DataIntegrationFields.RequestList(
				new List<DataIntegrationFields.OrderParameters>{ orderData }
			)
		);
	}

	public static String getBodyResponse() {
		DataIntegrationFields.ResponseParametersWrapper itemResponse =
			new DataIntegrationFields.ResponseParametersWrapper();
		itemResponse.hasError = false;
		itemResponse.errorMessage = '';
		itemResponse.salesforceId = '802000000000001AAA';
		itemResponse.externalId = 'ITEM-OUT-1';
		itemResponse.sobjectType = 'OrderItem';

		DataIntegrationFields.ResponseParametersWrapper orderResponse =
			new DataIntegrationFields.ResponseParametersWrapper();
		orderResponse.hasError = false;
		orderResponse.errorMessage = '';
		orderResponse.salesforceId = '801000000000001AAA';
		orderResponse.externalId = 'ORDER-OUT-1';
		orderResponse.sobjectType = 'Order';
		orderResponse.items =
			new List<DataIntegrationFields.ResponseParametersWrapper>{
				itemResponse
			};
		return JSON.serialize(
			new List<DataIntegrationFields.ResponseParametersWrapper>{
				orderResponse
			}
		);
	}

	public static String getBodyResponseError() {
		DataIntegrationFields.ResponseParametersWrapper response =
			new DataIntegrationFields.ResponseParametersWrapper();
		response.hasError = true;
		response.errorMessage = 'Invalid Order';
		response.externalId = 'ORDER-ERROR';
		response.sobjectType = 'Order';
		return JSON.serialize(
			new List<DataIntegrationFields.ResponseParametersWrapper>{
				response
			}
		);
	}
}
