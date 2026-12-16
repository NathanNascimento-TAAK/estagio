global with sharing class DataIntegrationFields {
	public interface FieldData {
		List<String> getRequiredFields();
		String getFieldKey();
		String getFieldId();
		String getExternalId();
		SObject deserialize();
	}

	public interface FieldDataChild {
		List<String> getRequiredFields();
		String getFieldId();
		String getFieldExternal();
		String getParentId();
		String getParentKey();
		SObject deserialize();
	}

	global class OrderINData implements FieldData {
		global String id;
		global String externalId;
		global String status;
		global Date effectiveDate;
		global Datetime deliveryDate;
		global String accountExternalId;
		global String accountAddressExternalId;
		global String paymentTermExternalId;
		global String distributionCenterExternalId;
		global String pricebook2ExternalId;
		global List<OrderItemINData> orderItemList { get; set; }

		global Order deserialize() {
			Order orderRecord = new Order(
				ExternalId__c = this.externalId,
				Status = this.status,
				EffectiveDate = this.effectiveDate,
				Delivery_Date__c = this.deliveryDate,
				Account = new Account(ExternalId__c = this.accountExternalId),
				Account_Address__r = new Account_Address__c(
					ExternalId__c = this.accountAddressExternalId
				),
				Payment_Term__r = new Payment_Term__c(
					ExternalId__c = this.paymentTermExternalId
				),
				Pricebook2 = new Pricebook2(
					ExternalId__c = this.pricebook2ExternalId
				)
			);

			if (!String.isBlank(this.distributionCenterExternalId)) {
				orderRecord.Distribution_Center__r =
					new Distribution_Center__c(
						ExternalId__c = this.distributionCenterExternalId
					);
			}
			return orderRecord;
		}

		global List<String> getRequiredFields() {
			return new List<String>{
				'ExternalId__c',
				'EffectiveDate',
				'Status'
			};
		}

		global List<String> getRequiredLookups() {
			return new List<String>{
				'AccountId',
				'Account_Address__c',
				'Payment_Term__c',
				'Pricebook2Id'
			};
		}

		global String getFieldKey() {
			return 'ExternalId__c';
		}

		global String getFieldId() {
			return 'Id';
		}

		global String getExternalId() {
			return this.externalId;
		}
	}

	global class OrderItemINData implements FieldDataChild {
		global String id;
		global String externalId;
		global Decimal quantity;
		global Decimal unitPrice;
		global String orderExternalId;
		global String productExternalId;
		global Id orderId;
		global Id productId;
		global Id pricebookEntryId;

		global OrderItem deserialize() {
			return new OrderItem(
				ExternalId__c = this.externalId + ' - ' + this.orderExternalId,
				Quantity = this.quantity,
				UnitPrice = this.unitPrice,
				OrderId = this.orderId,
				Product2Id = this.productId,
				PricebookEntryId = this.pricebookEntryId
			);
		}

		global List<String> getRequiredFields() {
			return new List<String>{
				'ExternalId__c',
				'Quantity',
				'UnitPrice',
				'OrderId',
				'Product2Id',
				'PricebookEntryId'
			};
		}

		global String getFieldId() {
			return 'Id';
		}

		global String getFieldExternal() {
			return 'ExternalId__c';
		}

		global String getParentId() {
			return 'OrderId';
		}

		global String getParentKey() {
			return this.orderExternalId;
		}
	}

	global virtual class Response {
		global Boolean hasError;
		global String errorMessage;
		global String salesforceId;
		global String externalId;
		global String sobjectType;

		global void success(String salesforceId, String externalId, String sobjectType) {
			this.hasError = false;
			this.errorMessage = '';
			this.salesforceId = salesforceId;
			this.externalId = externalId;
			this.sobjectType = sobjectType;
		}

		global void error(String externalId, String errorMessage, String sobjectType) {
			this.hasError = true;
			this.errorMessage = errorMessage;
			this.externalId = externalId;
			this.sobjectType = sobjectType;
		}

		global void error(
			String salesforceId,
			String externalId,
			String errorMessage,
			String sobjectType
		) {
			this.hasError = true;
			this.errorMessage = errorMessage;
			this.salesforceId = salesforceId;
			this.externalId = externalId;
			this.sobjectType = sobjectType;
		}
	}

	global class ResponseParent extends Response {
		global List<Response> items;
	}

	global class CalloutResponse {
		global Boolean hasError;
		global String errorMessage;
		global String salesforceId;
		global Integer statusCode;
		global String status;
		global ResponseParametersWrapper parsedResponse;
		global List<ResponseParametersWrapper> parsedResponses;

		global CalloutResponse() {
			this.hasError = false;
			this.errorMessage = '';
		}

		global CalloutResponse(String errorMessage) {
			this.hasError = true;
			this.errorMessage = errorMessage;
		}

		global CalloutResponse(
			ResponseParametersWrapper response,
			Boolean hasError
		) {
			this.hasError = hasError;
			this.errorMessage = '';
			this.parsedResponse = response;
		}

		global CalloutResponse(
			List<ResponseParametersWrapper> responseList,
			Boolean hasError
		) {
			this.hasError = hasError;
			this.errorMessage = '';
			this.parsedResponses = responseList;
		}
	}

	global class ResponseParametersWrapper {
		global Boolean hasError;
		global String errorMessage;
		global String salesforceId;
		global String externalId;
		global String sobjectType;
		global List<ResponseParametersWrapper> items;
	}

	global class RequestList {
		global List<OrderParameters> orderRequestList;

		global RequestList() {}

		global RequestList(List<OrderParameters> orderRequestList) {
			this.orderRequestList = orderRequestList;
		}
	}

	global class InboundRequestList {
		global List<OrderINData> orderRequestList;

		global InboundRequestList() {}
	}

	global class OrderParameters {
		global String externalId;
		global String status;
		global Date effectiveDate;
		global DateTime deliveryDate;
		global String distributionCenterExternalId;
		global String accountExternalId;
		global String accountAddressExternalId;
		global String paymentTermExternalId;
		global String pricebook2ExternalId;
		global String shippingType;
		global String erp;
		global String name;
		global List<OrderItemParameters> orderItemList;

		global OrderParameters() {
			this.orderItemList = new List<OrderItemParameters>();
		}

		global OrderParameters(Order orderRecord) {
			this.externalId = orderRecord.ExternalId__c == null ? generateNewExternalId().left(7) : orderRecord.ExternalId__c;
			this.status = orderRecord.Status;
			this.effectiveDate = orderRecord.EffectiveDate;
			this.deliveryDate = orderRecord.Delivery_Date__c;
			this.distributionCenterExternalId = orderRecord.Distribution_Center__r.ExternalId__c;
			this.accountExternalId =
				orderRecord.Account.ExternalId__c;

			this.accountAddressExternalId =
				orderRecord.Account_Address__r.ExternalId__c;

			this.paymentTermExternalId =
				orderRecord.Payment_Term__r.ExternalId__c;

			this.pricebook2ExternalId =
				orderRecord.Pricebook2.ExternalId__c;

			this.shippingType = 'FOB';
			this.erp = orderRecord.ERP__c == null ? generateNewErpCode().left(14) : orderRecord.ERP__c;
			this.name = orderRecord.Name;

			this.orderItemList = new List<OrderItemParameters>();

			if (orderRecord.OrderItems != null) {
				for (OrderItem item : orderRecord.OrderItems) {
					this.orderItemList.add(
						new OrderItemParameters(item)
					);
				}
			}
		}

		global Map<String, Object> toMap() {
				Map<String, Object> payload = new Map<String, Object>();

				payload.put('Shipping_Type__c', shippingType);
				payload.put('ExternalId__c', externalId);
				payload.put('DistributionCenterId', new Map<String, Object>{
					'ExternalId__c' => distributionCenterExternalId
				});

				payload.put('Pricebook2', new Map<String, Object>{
					'ExternalId__c' => pricebook2ExternalId
				});

				payload.put('EffectiveDate', effectiveDate);
				payload.put('DeliveryDate', deliveryDate);
				payload.put('ContractId', new Map<String, Object>{
					'ExternalId__c' => '1'
				});
				payload.put('Payment_Condition__r', new Map<String, Object>{
					'ExternalId__c' => paymentTermExternalId
				});

				payload.put('Account_Address__r', new Map<String, Object>{
					'ExternalId__c' => accountAddressExternalId
				});

				payload.put('Customer__r', new Map<String, Object>{
					'ExternalId__c' => accountExternalId
				});

				payload.put('Status', status);
				payload.put('ERP__c', erp);

				payload.put('Account', new Map<String, Object>{
					'ExternalId__c' => accountExternalId
				});

				List<Object> items = new List<Object>();

				for (OrderItemParameters item : orderItemList) {
					items.add(item.toMap());
				}

				payload.put('OrderItems', items);
				payload.put('Name', name);

				return payload;
			}
		}

	global class OrderItemParameters {
		global String externalId;
		global Decimal quantity;
		global Decimal unitPrice;
		global String orderExternalId;
		global String productExternalId;

		global OrderItemParameters() {}

		global OrderItemParameters(OrderItem item) {
			this.externalId = item.ExternalId__c == null ? generateNewExternalId().left(14) : item.ExternalId__c;
			this.quantity = item.Quantity;
			this.unitPrice = item.UnitPrice;
			this.orderExternalId = item.Order.ExternalId__c;
			this.productExternalId = item.Product2.ExternalId__c;
		}

		global Map<String, Object> toMap() {
			return new Map<String, Object>{
				'ExternalId__c' => externalId,
				'Quantity' => quantity,
				'UnitPrice' => unitPrice,
				'productExternalId' => productExternalId
			};
		}
	}

	private static String generateNewExternalId() {
		return 'EXT-' + String.valueOf(Math.abs(Crypto.getRandomInteger()));
	}

	private static String generateNewErpCode() {
		return 'ERP-' + String.valueOf(Math.abs(Crypto.getRandomInteger()));
	}
}
