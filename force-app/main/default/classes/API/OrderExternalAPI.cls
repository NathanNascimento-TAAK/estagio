@RestResource(urlMapping='/externalOrder/*')
global with sharing class OrderExternalAPI {
    @HttpGet
    global static Order getExternalOrder() {
        Integration_Log__c iLog = new Integration_Log__c();
        iLog.Execution_Date__c = Datetime.now();
        String externalId = RestContext.request.params.get('externalId');

        if (String.isBlank(externalId)) {
            throw new CalloutException('ExternalId parameter is required');
        }

        Http http = new Http();
        HttpRequest request = new HttpRequest();

        String query =
            'SELECT Id, Name, ExternalId__c FROM Order WHERE ExternalId__c = ' + externalId +
            ' LIMIT 1';
        String endpoint = 'callout:Eduardo_Eu/services/data/v68.0/query/?q=' +
            EncodingUtil.urlEncode(query, 'UTF-8');

        request.setEndpoint(endpoint);
        iLog.Endpoint__c = endpoint;
        request.setMethod('GET');
        HttpResponse response = http.send(request);

        if (response.getStatusCode() == 200) {
            iLog.Status__c = String.valueOf(response.getStatusCode()) + ' - ' + response.getStatus();
            iLog.Payload_Out__c = (String) response.getBody();
            Map<String, Object> result =
                (Map<String, Object>) JSON.deserializeUntyped(response.getBody());

            List<Object> records = (List<Object>) result.get('records');

            if (records.isEmpty()) {
                return null;
            }

            Map<String, Object> record =
                (Map<String, Object>) records[0];
            insert iLog;
            return (Order) JSON.deserialize(
                JSON.serialize(record),
                Order.class
            );
            

        } else {
            iLog.Status__c = String.valueOf(response.getStatusCode()) + ' - ' + response.getStatus();
            iLog.Error_Message__c = 'Failed to retrieve order: ' + String.valueOf(response.getStatusCode()) + ' - ' + (String) response.getStatus() + ' - ' + (String) response.getBody();
            insert iLog;
            throw new AuraHandledException('Failed to retrieve order: ' +
                    response.getStatus() + ' - ' +
                    response.getBody());
        }
    }

    @HttpPost
    global static String sendOrders(List<String> orderIds) {
        CalloutOrder.executeCalloutOrder(orderIds);
        return 'Callout executed for orders: ' + String.join(orderIds, ', ');
        /*Order order = [SELECT Name, AccountId, Distribution_Center__c, Account_Address__c, Payment_Term__c, EffectiveDate, Delivery_Date__c, Pricebook2Id, ExternalId__c, Status FROM Order WHERE Id = :orderId LIMIT 1];
        
        String accExtId = [SELECT ExternalId__c FROM Account WHERE Id = :order.AccountId LIMIT 1].ExternalId__c;
        String accAddressExtId = [SELECT ExternalId__c FROM Account_Address__c WHERE Id = :order.Account_Address__c LIMIT 1].ExternalId__c;
        String pricebookExtId = [SELECT ExternalId__c FROM Pricebook2 WHERE Id = :order.Pricebook2Id LIMIT 1].ExternalId__c;
        String dcExtId = [SELECT ExternalId__c FROM Distribution_Center__c WHERE Id = :order.Distribution_Center__c LIMIT 1].ExternalId__c;
        String ptExtId = [SELECT ExternalId__c FROM Payment_Term__c WHERE Id = :order.Payment_Term__c LIMIT 1].ExternalId__c;
        
        if (order == null) {
            throw new CalloutException('Order not found: ' + orderId);
        }
        List<OrderItem> listOrdItem = [SELECT Product2Id, ExternalId__c, Quantity, UnitPrice FROM OrderItem WHERE OrderId = :order.Id];
        List<Map<String, Object>> ordItemsJson = new List<Map<String, Object>>();
        for(OrderItem item : listOrdItem) {
            String productExtId = [SELECT ExternalId__c FROM Product2 WHERE Id = :item.Product2Id LIMIT 1][0].ExternalId__c;
            ordItemsJson.add(new Map<String, Object>{
                'ExternalId__c' => item.ExternalId__c,
                'Quantity' => item.Quantity,
                'UnitPrice' => item.UnitPrice,
                'productExternalId' => productExtId
            });
        }
        Datetime dataHoje = Datetime.now();
        Integration_Log__c iLog = new Integration_Log__c();
        iLog.Execution_Date__c = dataHoje;
        Http http = new Http();
        HttpRequest request = new HttpRequest();
        String endpoint = 'callout:Eduardo_Eu/services/apexrest/totvs';
        iLog.Endpoint__c = endpoint;
        request.setMethod('POST');
        request.setEndpoint(endpoint);
        request.setHeader('Content-Type', 'application/json');
        Map<String, Object> payload = new Map<String, Object>{
            'Shipping_Type__c' => 'FOB',
            'ExternalId__c' => extId,
            'Pricebook2' => new Map<String, Object>{
                'ExternalId__c' => pricebookExtId
            },
            'EffectiveDate' => Date.newInstance(2026, 11, 26),
            'Payment_Condition__r' => new Map<String, Object>{
                'ExternalId__c' => ptExtId
            },
            'Account_Address__r' => new Map<String, Object>{
                'ExternalId__c' => accAddressExtId
            },
            'Customer__r' => new Map<String, Object>{
                'ExternalId__c' => accExtId
            },
            'Status' => 'Draft',
            'ERP__c' => 'ERP-88',
            'DeliveryDate' => Date.newInstance(2026, 11, 26),
            'ContractId' => new Map<String, Object>{
                'ExternalId__c' => '1'
            },
            'DistributionCenterId' => new Map<String, Object>{
                'ExternalId__c' => dcExtId
            },
            'Account' => new Map<String, Object>{
                'ExternalId__c' => accExtId
            },
            'OrderItems' => JSON.serialize(ordItemsJson),
            'Name' => 'pedido nathan v413'
        };
        String jsonPayload = JSON.serialize(payload);
        System.debug(jsonPayload);
        request.setBody(jsonPayload);
            /*JSON.serialize(new Map<String, Object>{
            'Name' => 'order externa do Nathan v7',
            'Account' => new Map<String, Object>{
                'ExternalId__c' => accExtId
            },
            'Status' => order.Status,
            'Customer__r' => new Map<String, Object>{
                'ExternalId__c' => accExtId
            },
            'Account_Address__r' => new Map<String, Object>{
                'ExternalId__c' => accAddressExtId
            },
            'Payment_Condition__r' => new Map<String, Object>{
                'ExternalId__c' => ptExtId
            },
            'EffectiveDate' => order.EffectiveDate,
            'Pricebook2' => new Map<String, Object>{
                'ExternalId__c' => pricebookExtId
            },
            'ExternalId__c' => 332333333,
            'Shipping_Type__c' => 'FOB',
            'Delivery_Date__c' => order.Delivery_Date__c,
            'ERP_Code' => 'NATHAN01',
            'OrderItems' => JSON.serialize(ordItemsJson)
        }));--
        
        
        iLog.Payload_In__c = (String) request.getMethod() + '\n' + 'Content-Type: ' + (String) request.getHeader('Content-Type') + '\n' + (String) request.getBody();
        HttpResponse response = http.send(request);
        if (response.getStatusCode() == 200 || response.getStatusCode() == 201) {
            iLog.Status__c = String.valueOf(response.getStatusCode()) + ' - ' + (String) response.getStatus();
            iLog.Payload_Out__c = (String) response.getBody();
            insert iLog;
            return 'Order sent successfully: ' + response.getBody();
        } else {
            iLog.Status__c = String.valueOf(response.getStatusCode()) + ' - ' + response.getStatus();
            iLog.Payload_Out__c = response.getBody();
            iLog.Error_Message__c = 'Failed to send order: ' + response.getStatus() + ' - ' + response.getBody();
            insert iLog;
            return 'Failed to send order: ' + response.getStatus() + ' - ' + response.getBody();
        }*/ 
    }
    private static String generateExternalId() {
        return String.valueOf(Math.abs(Crypto.getRandomInteger())) + '-' + String.valueOf(Math.abs(Crypto.getRandomInteger()));
    }
}
