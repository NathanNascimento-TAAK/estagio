@RestResource(urlMapping='/upsertOrder/*')
global with sharing class IntegrationInboundOrder {
	@HttpPost
	global static void doPost() {
		RestRequest request = RestContext.request;
		RestResponse response = RestContext.response;
		String requestBody = request.requestBody == null
			? ''
			: request.requestBody.toString();
		String responseBody;
		String errorMessage = '';
		Integer statusCode = 400;
		List<String> externalIds = new List<String>();
		Savepoint savepoint = Database.setSavepoint();

		try {
			DataIntegrationFields.InboundRequestList requestData =
				(DataIntegrationFields.InboundRequestList) JSON.deserialize(
					requestBody,
					DataIntegrationFields.InboundRequestList.class
				);
			if (requestData == null || requestData.orderRequestList == null) {
				throw new IntegrationRequestException(
					'Request must contain an orderRequestList array.'
				);
			}

			for (
				DataIntegrationFields.OrderINData orderData :
				requestData.orderRequestList
			) {
				if (!String.isBlank(orderData.externalId)) {
					externalIds.add(orderData.externalId);
				}
			}

			List<DataIntegrationFields.ResponseParent> orderResponses =
				processOrders(requestData.orderRequestList);
			Boolean hasErrors = hasErrors(orderResponses);
			statusCode = hasErrors ? 400 : 200;
			responseBody = JSON.serialize(orderResponses);
			errorMessage = getErrors(orderResponses);
		} catch (Exception e) {
			Database.rollback(savepoint);
			errorMessage = e.getMessage();
			statusCode = isClientError(e) ? 400 : 500;
			responseBody = JSON.serialize(new Map<String, String>{
				'status' => 'error',
				'message' => errorMessage
			});
		}

		response.statusCode = statusCode;
		response.responseBody = Blob.valueOf(responseBody);
		IntegrationLog.createLog(
			'Order',
			externalIds,
			'Inbound',
			requestBody,
			responseBody,
			errorMessage,
			System.Url.getOrgDomainUrl().toExternalForm() +
				'/services/apexrest/upsertOrder',
			statusCode,
			statusCode >= 400,
			false
		);
	}

	@TestVisible
	private static List<DataIntegrationFields.ResponseParent> processOrders(
		List<DataIntegrationFields.OrderINData> orderRequestList
	) {
		if (orderRequestList == null || orderRequestList.isEmpty()) {
			throw new IntegrationRequestException(
				'At least one Order is required.'
			);
		}

		List<Order> ordersToUpsert = new List<Order>();
		List<String> orderExternalIds = new List<String>();
		List<DataIntegrationFields.ResponseParent> orderResponses =
			new List<DataIntegrationFields.ResponseParent>();
		Map<String, String> orderExternalIdToOrderItem =
			new Map<String, String>();
		Map<String, List<DataIntegrationFields.Response>> itemResponses =
			new Map<String, List<DataIntegrationFields.Response>>();

		List<DataIntegrationFields.OrderItemINData> itemData =
			fillOrderItemListToUpsert(
				orderRequestList,
				orderExternalIdToOrderItem
			);
		FactoryDataIntegration.convertSObject(
			new Order(),
			'IN',
			orderRequestList,
			orderResponses,
			ordersToUpsert,
			orderExternalIds
		);

		if (!ordersToUpsert.isEmpty()) {
			IntegrationUtils.upsertRecords(
				Database.upsert(
					ordersToUpsert,
					Order.Fields.ExternalId__c,
					false
				),
				orderResponses,
				ordersToUpsert,
				Order.Fields.ExternalId__c
			);
		}

		Set<String> successfulOrderExternalIds = new Set<String>();
		for (
			DataIntegrationFields.ResponseParent orderResponse :
			orderResponses
		) {
			if (
				orderResponse.hasError != true &&
				!String.isBlank(orderResponse.externalId)
			) {
				successfulOrderExternalIds.add(orderResponse.externalId);
			}
		}
		List<DataIntegrationFields.OrderItemINData> validItemData =
			new List<DataIntegrationFields.OrderItemINData>();
		for (DataIntegrationFields.OrderItemINData item : itemData) {
			if (successfulOrderExternalIds.contains(item.orderExternalId)) {
				validItemData.add(item);
			}
		}

		if (!validItemData.isEmpty()) {
			upsertOrderItem(
				validItemData,
				orderExternalIdToOrderItem,
				itemResponses
			);
		}

		fillResponseList(orderResponses, itemResponses);
		return orderResponses;
	}

	public static List<DataIntegrationFields.OrderItemINData> fillOrderItemListToUpsert(
		List<DataIntegrationFields.OrderINData> orderRequestList,
		Map<String, String> orderExternalIdToOrderItemMap
	) {
		List<DataIntegrationFields.OrderItemINData> itemData =
			new List<DataIntegrationFields.OrderItemINData>();
		for (DataIntegrationFields.OrderINData orderData : orderRequestList) {
			if (orderData.orderItemList == null) {
				continue;
			}
			for (
				DataIntegrationFields.OrderItemINData itemDataRecord :
				orderData.orderItemList
			) {
				itemDataRecord.orderExternalId = orderData.externalId;
				orderExternalIdToOrderItemMap.put(
					itemDataRecord.externalId,
					orderData.externalId
				);
				itemData.add(itemDataRecord);
			}
		}
		return itemData;
	}

	public static void upsertOrderItem(
		List<DataIntegrationFields.OrderItemINData> itemData,
		Map<String, String> orderExternalIdToOrderItem,
		Map<String, List<DataIntegrationFields.Response>> itemResponses
	) {
		resolveOrderItemLookups(itemData);
		List<OrderItem> itemsToUpsert = new List<OrderItem>();
		FactoryDataIntegration.convertSObjectChild(
			new OrderItem(),
			'IN',
			itemData,
			itemResponses,
			itemsToUpsert
		);

		if (itemsToUpsert.isEmpty()) {
			return;
		}

		TriggerHandler.bypass('OrderItemTrigger');
		try {
			IntegrationUtils.upsertChildRecords(
				Database.upsert(
					itemsToUpsert,
					OrderItem.Fields.ExternalId__c,
					false
				),
				itemResponses,
				itemsToUpsert,
				orderExternalIdToOrderItem,
				OrderItem.Fields.ExternalId__c
			);
		} finally {
			TriggerHandler.clearBypass('OrderItemTrigger');
		}
	}

	private static void resolveOrderItemLookups(
		List<DataIntegrationFields.OrderItemINData> itemData
	) {
		Set<String> orderExternalIds = new Set<String>();
		Set<String> productExternalIds = new Set<String>();
		for (DataIntegrationFields.OrderItemINData item : itemData) {
			if (!String.isBlank(item.orderExternalId)) {
				orderExternalIds.add(item.orderExternalId);
			}
			if (!String.isBlank(item.productExternalId)) {
				productExternalIds.add(item.productExternalId);
			}
		}

		Map<String, Order> ordersByExternalId = new Map<String, Order>();
		for (Order orderRecord : [
			SELECT Id, ExternalId__c, Pricebook2Id
			FROM Order
			WHERE ExternalId__c IN :orderExternalIds
		]) {
			if (ordersByExternalId.containsKey(orderRecord.ExternalId__c)) {
				throw new IntegrationRequestException(
					'Order ExternalId is not unique: ' +
					orderRecord.ExternalId__c
				);
			}
			ordersByExternalId.put(orderRecord.ExternalId__c, orderRecord);
		}

		Map<String, Product2> productsByExternalId =
			new Map<String, Product2>();
		for (Product2 product : [
			SELECT Id, ExternalId__c
			FROM Product2
			WHERE ExternalId__c IN :productExternalIds
		]) {
			if (productsByExternalId.containsKey(product.ExternalId__c)) {
				throw new IntegrationRequestException(
					'Product ExternalId is not unique: ' + product.ExternalId__c
				);
			}
			productsByExternalId.put(product.ExternalId__c, product);
		}

		Set<Id> productIds = new Set<Id>();
		Set<Id> pricebookIds = new Set<Id>();
		for (Order orderRecord : ordersByExternalId.values()) {
			pricebookIds.add(orderRecord.Pricebook2Id);
		}
		for (Product2 product : productsByExternalId.values()) {
			productIds.add(product.Id);
		}

		Map<String, PricebookEntry> entriesByLookup =
			new Map<String, PricebookEntry>();
		if (!productIds.isEmpty() && !pricebookIds.isEmpty()) {
			for (PricebookEntry entry : [
				SELECT Id, Product2Id, Pricebook2Id
				FROM PricebookEntry
				WHERE Product2Id IN :productIds
				  AND Pricebook2Id IN :pricebookIds
				  AND IsActive = true
			]) {
				entriesByLookup.put(
					lookupKey(entry.Pricebook2Id, entry.Product2Id),
					entry
				);
			}
		}

		for (DataIntegrationFields.OrderItemINData item : itemData) {
			Order orderRecord = ordersByExternalId.get(item.orderExternalId);
			Product2 product = productsByExternalId.get(item.productExternalId);
			if (orderRecord != null) {
				item.orderId = orderRecord.Id;
			}
			if (product != null) {
				item.productId = product.Id;
			}
			if (orderRecord != null && product != null) {
				PricebookEntry entry = entriesByLookup.get(
					lookupKey(orderRecord.Pricebook2Id, product.Id)
				);
				if (entry != null) {
					item.pricebookEntryId = entry.Id;
				}
			}
		}
	}

	private static String lookupKey(Id pricebookId, Id productId) {
		return String.valueOf(pricebookId) + ':' + String.valueOf(productId);
	}

	public static Boolean fillResponseList(
		List<DataIntegrationFields.ResponseParent> orderResponseList,
		Map<String, List<DataIntegrationFields.Response>> itemResponseList
	) {
		Boolean hasAnyError = false;
		for (DataIntegrationFields.ResponseParent orderResponse : orderResponseList) {
			orderResponse.items = new List<DataIntegrationFields.Response>();
			if (itemResponseList.containsKey(orderResponse.externalId)) {
				orderResponse.items.addAll(
					itemResponseList.get(orderResponse.externalId)
				);
			} else if (itemResponseList.containsKey(orderResponse.salesforceId)) {
				orderResponse.items.addAll(
					itemResponseList.get(orderResponse.salesforceId)
				);
			}
			if (orderResponse.hasError == true) {
				hasAnyError = true;
			}
			for (DataIntegrationFields.Response itemResponse : orderResponse.items) {
				if (itemResponse.hasError == true) {
					hasAnyError = true;
				}
			}
		}
		return hasAnyError;
	}

	public static String getErrors(
		List<DataIntegrationFields.ResponseParent> orderResponseList
	) {
		List<String> errors = new List<String>();
		for (DataIntegrationFields.ResponseParent orderResponse : orderResponseList) {
			if (orderResponse.hasError == true) {
				errors.add(orderResponse.errorMessage);
			}
			if (orderResponse.items == null) {
				continue;
			}
			for (DataIntegrationFields.Response itemResponse : orderResponse.items) {
				if (itemResponse.hasError == true) {
					errors.add(itemResponse.errorMessage);
				}
			}
		}
		return String.join(errors, '. ');
	}

	private static Boolean hasErrors(
		List<DataIntegrationFields.ResponseParent> responses
	) {
		for (DataIntegrationFields.ResponseParent response : responses) {
			if (response.hasError == true) {
				return true;
			}
			if (response.items == null) {
				continue;
			}
			for (DataIntegrationFields.Response itemResponse : response.items) {
				if (itemResponse.hasError == true) {
					return true;
				}
			}
		}
		return false;
	}

	private static Boolean isClientError(Exception e) {
		return e instanceof IntegrationRequestException ||
			e instanceof DmlException ||
			e instanceof JSONException ||
			e instanceof TypeException;
	}

	private class IntegrationRequestException extends Exception {}
}
