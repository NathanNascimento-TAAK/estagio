@RestResource(urlMapping='/totvs/*')
global with sharing class RecieveExternalOrderAPI {
    @HttpPost
    global static void processRequest() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;

        String requestBody = req.requestBody.toString();

        String responseBody = '';
        Integer statusCode = 200;
        String mensagemErro = '';

        try {
            Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(requestBody);
            Order newOrder = new Order();
            newOrder.Name = (String) payload.get('Name');
            newOrder.Status = (String) payload.get('Status');
            newOrder.ExternalId__c = String.valueOf(payload.get('ExternalId'));
            newOrder.Delivery_Date__c = Date.valueOf(String.valueOf(payload.get('Delivery_Date')));
            newOrder.EffectiveDate = Date.valueOf(String.valueOf(payload.get('EffectiveDate')));
            String dcExtId = String.valueOf(payload.get('Distribution_Center'));
            String accAddressExtId = String.valueOf(payload.get('Account_Address'));
            String pricebookExtId = String.valueOf(payload.get('Pricebook'));
            String accExtId = String.valueOf(payload.get('Account'));
            String ptExtId = String.valueOf(payload.get('Payment_Term'));
            
            newOrder.Distribution_Center__c = [SELECT Id FROM Distribution_Center__c WHERE ExternalId__c = :dcExtId LIMIT 1][0].Id;
            if (payload.get('EffectiveDate') != null) {
                newOrder.EffectiveDate = Date.valueOf(
                    String.valueOf(payload.get('EffectiveDate'))
                );
            }
            newOrder.Pricebook2Id = [SELECT Id FROM Pricebook2 WHERE ExternalId__c = :pricebookExtId LIMIT 1][0].Id;
            newOrder.AccountId = [SELECT Id FROM Account WHERE ExternalId__c = :accExtId LIMIT 1][0].Id;
            newOrder.Account_Address__c = [SELECT Id FROM Account_Address__c WHERE ExternalId__c = :accAddressExtId AND Account__c = :newOrder.AccountId LIMIT 1][0].Id;
            

            Payment_Term__c pt = [SELECT Id FROM Payment_Term__c WHERE ExternalId__c = :ptExtId LIMIT 1][0];

            newOrder.Payment_Term__c = pt.Id;
            /*
            List<OrderItem> listOrdItem = [SELECT ExternalId__c, Quantity, UnitPrice FROM OrderItem WHERE OrderId = :order.Id];
            List<Map<String, Object>> ordItemsJson = new List<Map<String, Object>>();
            for(OrderItem item : listOrdItem) {
                    ordItemsJson.add(new Map<String, Object>{
                        'OrderItem' => new Map<String, Object> {
                            'ExternalId__c' => item.ExternalId__c,
                            'Quantity' => item.Quantity,
                            'UnitPrice' => item.UnitPrice
                        }
                });
            }*/
            List<Object> items = (List<Object>) payload.get('OrderItems');
            upsert newOrder;
            List<OrderItem> newOrdItems = new List<OrderItem>();
            for(Object item : items) {
                Map<String, Object> itemMap = (Map<String, Object>) item;
                OrderItem newOrdItem = new OrderItem();
                String productExtId = String.valueOf(itemMap.get('ProductExtId'));
                String itemExtId = String.valueOf(itemMap.get('ExternalId'));
                newOrdItem.Product2Id = [SELECT Id FROM Product2 WHERE ExternalId__c = :productExtId LIMIT 1][0].Id;
                newOrdItem.Quantity = Decimal.valueOf(String.valueOf(itemMap.get('Quantity')));
                newOrdItem.UnitPrice = Decimal.valueOf(String.valueOf(itemMap.get('UnitPrice')));
                newOrdItem.PricebookEntryId = [SELECT Id FROM PricebookEntry WHERE Product2Id = :newOrdItem.Product2Id LIMIT 1][0].Id;
                newOrdItem.ExternalId__c = itemExtId;
                newOrdItem.OrderId = newOrder.Id;
                newOrdItems.add(newOrdItem);
            }
            TriggerHandler.bypass('OrderItemTrigger');
            upsert newOrdItems;
            TriggerHandler.clearAllBypasses();

            responseBody = JSON.serialize(
                new Map<String, Object>{
                    'status' => 'success',
                    'message' => 'Order created successfully',
                    'orderId' => newOrder.Id,
                    'externalId' => newOrder.ExternalId__c
                }
            );

            statusCode = 201;

            res.statusCode = statusCode;
            res.responseBody = Blob.valueOf(responseBody);

        } catch (Exception e) {

            statusCode = 500;

            mensagemErro =
                e.getMessage() +
                ' | Line: ' + e.getLineNumber();

            responseBody = JSON.serialize(
                new Map<String, String>{
                    'status' => 'error',
                    'message' => mensagemErro
                }
            );

            res.statusCode = statusCode;
            res.responseBody = Blob.valueOf(responseBody);

        } finally {
            registerLog(req.requestURI, req.httpMethod, requestBody, responseBody, statusCode, mensagemErro);
        }
    }

    private static void registerLog(String endpoint, String metodo, String requestBody, String responseBody, Integer statusCode, String mensagemErro) {
        Integration_Log__c iLog = new Integration_Log__c();

        iLog.Execution_Date__c = Datetime.now();
        iLog.Endpoint__c = endpoint;
        iLog.Status__c = metodo + ' - ' + String.valueOf(statusCode);

        iLog.Payload_In__c = requestBody;
        iLog.Payload_Out__c = responseBody;
        iLog.Error_Message__c = mensagemErro;

        insert iLog;
    }
}