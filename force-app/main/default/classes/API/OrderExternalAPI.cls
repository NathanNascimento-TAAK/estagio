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
        String endpoint = 'https://orgfarm-028e8f3cef-dev-ed.develop.my.salesforce.com/services/data/v68.0/query/?q=' +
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
    global static String sendOrder(String orderId) {
        Order order = [SELECT Id, Name, AccountId, Account_Address__c, Payment_Term__c, EffectiveDate, Delivery_Date__c, Pricebook2Id, Status FROM Order WHERE Id = :orderId LIMIT 1];
        if (order == null) {
            throw new CalloutException('Order not found: ' + orderId);
        }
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
        request.setBody(JSON.serialize(new Map<String, Object>{
            'Name' => 'order externa do Nathan v6.1',
            'Account' => new Map<String, Object>{
                'ExternalId__c' => 1
            },
            'Status' => order.Status,
            'Customer__r' => new Map<String, Object>{
                'ExternalId__c' => 1
            },
            'Account_Address__r' => new Map<String, Object>{
                'ExternalId__c' => 1
            },
            'Payment_Condition__r' => new Map<String, Object>{
                'ExternalId__c' => 1
            },
            'EffectiveDate' => order.EffectiveDate,
            'Pricebook2' => new Map<String, Object>{
                'ExternalId__c' => 1
            },
            'ExternalId__c' => 332332333,
            'Shipping_Type__c' => 'FOB',
            'Delivery_Date__c' => order.Delivery_Date__c,
            'OrderItems' => JSON.serialize(ordItemsJson)
        }));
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
        }
    }
}