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
            EncodingUtil.urlEncode(query + '1', 'UTF-8');

        request.setEndpoint(endpoint);
        iLog.Endpoint__c = endpoint;
        request.setMethod('GET');
        request.setHeader('Authorization', 'Bearer ' + getAccessToken());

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


    public static String getAccessToken() {
        Http http = new Http();
        HttpRequest request = new HttpRequest();
        request.setEndpoint('https://orgfarm-028e8f3cef-dev-ed.develop.my.salesforce.com/services/oauth2/token');
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/x-www-form-urlencoded');
        String clientId = '3MVG94bpcMC_ekBjP7R90v8cj6OnL1N.8FHvJ_mCYOkJ8AigDHvSqpENtgvOp.MIndjX._H0gUjm.JGljb3gL';
        String clientSecret = 'A80BB6DF5FC6EA7E13AE8812F5E5C4774F4F212F57F6E4F8051F7CE8E7B5108D';
        String body = 'grant_type=client_credentials' + 
                      '&client_id=' + EncodingUtil.urlEncode(clientId, 'UTF-8') + 
                      '&client_secret=' + EncodingUtil.urlEncode(clientSecret, 'UTF-8');
        request.setBody(body);
        HttpResponse response = http.send(request);
        if (response.getStatusCode() == 200) {
            Map<String, Object> responseMap = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
            return (String) responseMap.get('access_token');
        } else {
            throw new CalloutException('Failed to retrieve access token: ' + response.getStatus() + ' - ' + response.getBody());
        }
    }

    @HttpPost
    global static String sendOrder(String orderId) {
        Order order = [SELECT Id, Name, AccountId, Account_Address__c, Payment_Term__c, EffectiveDate, Delivery_Date__c, Pricebook2Id, Status FROM Order WHERE Id = :orderId LIMIT 1];
        if (order == null) {
            throw new CalloutException('Order not found: ' + orderId);
        }
        Datetime dataHoje = Datetime.now();
        Integration_Log__c iLog = new Integration_Log__c();
        iLog.Execution_Date__c = dataHoje;
        Http http = new Http();
        HttpRequest request = new HttpRequest();
        String endpoint = 'https://orgfarm-028e8f3cef-dev-ed.develop.my.salesforce.com/services/apexrest/totvs';
        iLog.Endpoint__c = endpoint;
        request.setMethod('POST');
        request.setEndpoint(endpoint);
        request.setHeader('Content-Type', 'application/json');
        request.setHeader('Authorization', 'Bearer ' + getAccessToken());
        request.setBody(JSON.serialize(new Map<String, Object>{
            'Name' => 'order externa do Nathan v1.2',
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
            'ExternalId__c' => 121010121,
            'Shipping_Type__c' => 'FOB'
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