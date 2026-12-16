@RestResource(urlMapping='/teste/*')
global with sharing class OrderOwnOrgAPI {
	private static final String ENDPOINT =
		'https://orgfarm-5a3394e2fe-dev-ed.develop.my.salesforce.com/services/apexrest/upsertOrder';
	private static final Integer TIMEOUT_MILLISECONDS = 120000;

	@HttpPost
	global static String sendOrder(String orderId, String extId) {
		String payload = '';
		String responseBody = '';
		String errorMessage = '';
		Integer statusCode = 500;
		List<String> externalIds = new List<String>();
		if (!String.isBlank(extId)) {
			externalIds.add(extId);
		}

		try {
			if (String.isBlank(orderId)) {
				throw new CalloutException('Order Id is required.');
			}
			if (String.isBlank(extId)) {
				throw new CalloutException('ExternalId is required.');
			}

			SObject orderRecord = getOrder(orderId);
			payload = JSON.serialize(
				new Map<String, Object>{
					'orderRequestList' => new List<Object>{
						buildOrderPayload(orderRecord, extId)
					}
				}
			);

			HttpResponse response = IntegrationUtils.executeCallout(
				ENDPOINT,
				payload,
				new Map<String, String>{
					'Content-Type' => 'application/json'
				},
				'POST',
				TIMEOUT_MILLISECONDS
			);
			statusCode = response.getStatusCode();
			responseBody = response.getBody();
			if (statusCode < 200 || statusCode >= 300) {
				errorMessage =
					'Request failed: ' +
					statusCode +
					' - ' +
					response.getStatus() +
					' - ' +
					responseBody;
			}
		} catch (Exception e) {
			errorMessage = e.getMessage();
		}

		IntegrationLog.createLog(
			'Order',
			externalIds,
			'Outbound',
			payload,
			responseBody,
			errorMessage,
			ENDPOINT,
			statusCode,
			!String.isBlank(errorMessage),
			false
		);

		if (String.isBlank(errorMessage)) {
			return 'Order sent successfully: ' + responseBody;
		}
		return 'Failed to send order: ' + errorMessage;
	}

	private static SObject getOrder(String orderId) {
		String query =
			'SELECT Id, ExternalId__c, Status, EffectiveDate, Delivery_Date__c, ERP__c, Shipping_Type__c' +
			'Account.ExternalId__c, Account_Address__r.ExternalId__c, ' +
			'Payment_Term__r.ExternalId__c, Distribution_Center__r.ExternalId__c, ' +
			'Pricebook2.ExternalId__c, ' +
			'(SELECT ExternalId__c, Quantity, UnitPrice, Product2.ExternalId__c ' +
			'FROM OrderItems) ' +
			'FROM Order WHERE Id = \'' +
			String.escapeSingleQuotes(orderId) +
			'\' LIMIT 1';
		List<SObject> orders = Database.query(query);
		if (orders.isEmpty()) {
			throw new CalloutException('Order not found: ' + orderId);
		}
		return orders[0];
	}

	private static Map<String, Object> buildOrderPayload(
		SObject orderRecord,
		String externalId
	) {
		List<Object> items = new List<Object>();
		for (SObject item : orderRecord.getSObjects('OrderItems')) {
			SObject product = item.getSObject('Product2');
			items.add(
				new Map<String, Object>{
					'externalId' => item.get('ExternalId__c'),
					'quantity' => item.get('Quantity'),
					'unitPrice' => item.get('UnitPrice'),
					'productExternalId' => product.get('ExternalId__c')
				}
			);
		}

		SObject account = orderRecord.getSObject('Account');
		SObject accountAddress = orderRecord.getSObject('Account_Address__r');
		SObject paymentTerm = orderRecord.getSObject('Payment_Term__r');
		SObject distributionCenter = orderRecord.getSObject(
			'Distribution_Center__r'
		);
		SObject pricebook = orderRecord.getSObject('Pricebook2');

		return new Map<String, Object>{
			'externalId' => externalId,
			'status' => orderRecord.get('Status'),
			'effectiveDate' => orderRecord.get('EffectiveDate'),
			'deliveryDate' => orderRecord.get('Delivery_Date__c'),
			'accountExternalId' => account.get('ExternalId__c'),
			'accountAddressExternalId' => accountAddress.get('ExternalId__c'),
			'paymentTermExternalId' => paymentTerm.get('ExternalId__c'),
			'distributionCenterExternalId' => distributionCenter == null
				? null
				: distributionCenter.get('ExternalId__c'),
			'pricebook2ExternalId' => pricebook.get('ExternalId__c'),
			'orderItemList' => items
		};
	}
}
