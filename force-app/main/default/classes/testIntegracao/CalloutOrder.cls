public with sharing class CalloutOrder {
	private static final String ENDPOINT =
		'callout:Eduardo_Eu/services/apexrest/totvs';
	private static final Integer TIMEOUT_MILLISECONDS = 120000;

	public static DataIntegrationFields.CalloutResponse executeCalloutOrder(
		List<String> orderIdList) {
		if (orderIdList == null || orderIdList.isEmpty()) {
			return new DataIntegrationFields.CalloutResponse(
				'Lista de Order Id vazia.'
			);
		}

		String payload = '';
		String responseBody = '';
		List<Order> orders = new List<Order>();
		DataIntegrationFields.CalloutResponse calloutResponse;
		List<String> externalIdList = new List<String>();
		Integer statusCode = 500;
		String errorMessage = '';

		try {
			orders = getOrders(orderIdList);
			if (orders.isEmpty()) {
				throw new CalloutException(
					'Nenhum Order encontrado para os Ids informados.'
				);
			}

			List<DataIntegrationFields.OrderParameters> orderPayload =
				fillOrderRequestList(orders);
			payload = JSON.serialize(
				new DataIntegrationFields.RequestList(orderPayload)
			);
			for (Order orderRecord : orders) {
				externalIdList.add(orderRecord.ExternalId__c);
			}

			Map<String, String> headers = new Map<String, String>{
				'Content-Type' => 'application/json'
			};
			HttpResponse response = IntegrationUtils.executeCallout(
				ENDPOINT,
				payload,
				headers,
				'POST',
				TIMEOUT_MILLISECONDS
			);
			statusCode = response.getStatusCode();
			responseBody = response.getBody();
			calloutResponse = fillCalloutResponse(response);
			errorMessage = handlerError(calloutResponse);
		} catch (Exception e) {
			errorMessage = e.getMessage();
			calloutResponse = new DataIntegrationFields.CalloutResponse(
				errorMessage
			);
		}

		IntegrationLog.createLog(
			'Order',
			externalIdList,
			'Outbound',
			payload,
			responseBody,
			errorMessage,
			ENDPOINT,
			statusCode,
			calloutResponse.hasError,
			false
		);
		return calloutResponse;
	}

	public static List<Order> getOrders(List<String> orderIdList) {
		return [
			SELECT Id, ExternalId__c, Status, EffectiveDate, Delivery_Date__c,
				   Account.ExternalId__c,
				   Account_Address__r.ExternalId__c,
				   Payment_Term__r.ExternalId__c,
				   Distribution_Center__r.ExternalId__c,
				   Pricebook2.ExternalId__c,
				   (
					   SELECT Id, ExternalId__c, Quantity, UnitPrice,
							  Order.ExternalId__c, Product2.ExternalId__c
					   FROM OrderItems
				   )
			  FROM Order
			 WHERE Id IN :orderIdList
		];
	}

	public static List<DataIntegrationFields.OrderParameters> fillOrderRequestList(
		List<Order> orderList
	) {
		List<DataIntegrationFields.OrderParameters> orderRequestList =
			new List<DataIntegrationFields.OrderParameters>();
		for (Order orderRecord : orderList) {
			orderRequestList.add(
				new DataIntegrationFields.OrderParameters(orderRecord)
			);
		}
		return orderRequestList;
	}

	public static DataIntegrationFields.CalloutResponse fillCalloutResponse(
		HttpResponse response
	) {
		if (response.getStatusCode() < 200 || response.getStatusCode() >= 300) {
			return new DataIntegrationFields.CalloutResponse(
				'Request failed: ' +
				response.getStatusCode() +
				' - ' +
				response.getStatus() +
				' - ' +
				response.getBody()
			);
		}

		try {
			List<DataIntegrationFields.ResponseParametersWrapper> responses =
				(List<DataIntegrationFields.ResponseParametersWrapper>) JSON.deserialize(
					response.getBody(),
					List<DataIntegrationFields.ResponseParametersWrapper>.class
				);
			Boolean hasError = false;
			for (
				DataIntegrationFields.ResponseParametersWrapper orderResponse :
				responses
			) {
				if (orderResponse.hasError == true) {
					hasError = true;
				}
				if (orderResponse.items != null) {
					for (
						DataIntegrationFields.ResponseParametersWrapper itemResponse :
						orderResponse.items
					) {
						if (itemResponse.hasError == true) {
							hasError = true;
						}
					}
				}
			}
			return new DataIntegrationFields.CalloutResponse(
				responses,
				hasError
			);
		} catch (JSONException e) {
			return new DataIntegrationFields.CalloutResponse(
				'Invalid integration response: ' + e.getMessage()
			);
		}
	}

	public static String handlerError(
		DataIntegrationFields.CalloutResponse calloutResponse
	) {
		if (calloutResponse == null || !calloutResponse.hasError) {
			return '';
		}
		if (calloutResponse.parsedResponses == null) {
			return calloutResponse.errorMessage;
		}

		List<String> errors = new List<String>();
		for (
			DataIntegrationFields.ResponseParametersWrapper orderResponse :
			calloutResponse.parsedResponses
		) {
			if (orderResponse.hasError == true) {
				errors.add(
					formatError(orderResponse.externalId, orderResponse.errorMessage)
				);
			}
			if (orderResponse.items == null) {
				continue;
			}
			for (
				DataIntegrationFields.ResponseParametersWrapper itemResponse :
				orderResponse.items
			) {
				if (itemResponse.hasError == true) {
					errors.add(
						formatError(
							itemResponse.externalId,
							itemResponse.errorMessage
						)
					);
				}
			}
		}
		return String.join(errors, '\n');
	}

	private static String formatError(String externalId, String message) {
		return (String.isBlank(externalId) ? '' : externalId + ' => ') +
			(message == null ? 'Erro não detalhado' : message);
	}
}
