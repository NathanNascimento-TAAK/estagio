@RestResource(urlMapping='/totvs/*')
global with sharing class RecieveExternalOrderAPI {
    @HttpPost
    global static void processRequest() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;

        String requestBody = req.requestBody != null
            ? req.requestBody.toString()
            : '';

        String responseBody = '';
        Integer statusCode = 200;
        String mensagemErro = '';

        try {
            Map<String, Object> payload =
                (Map<String, Object>) JSON.deserializeUntyped(requestBody);

            Order newOrder = new Order();

            newOrder.Name = (String) payload.get('Name');
            newOrder.Status = (String) payload.get('Status');
            newOrder.ExternalId__c =
                String.valueOf(payload.get('ExternalId__c'));

            if (payload.get('EffectiveDate') != null) {
                newOrder.EffectiveDate = Date.valueOf(
                    String.valueOf(payload.get('EffectiveDate'))
                );
            }

            Map<String, Object> accountData =
                (Map<String, Object>) payload.get('Account');

            if (accountData != null) {
                newOrder.AccountId = buscarRelacionamento(
                    Order.AccountId,
                    accountData.get('ExternalId__c')
                );
            }

            Map<String, Object> addressData =
                (Map<String, Object>) payload.get('Account_Address__r');

            if (addressData != null) {
                newOrder.Account_Address__c = buscarRelacionamento(
                    Order.Account_Address__c,
                    addressData.get('ExternalId__c')
                );
            }

            Map<String, Object> paymentData =
                (Map<String, Object>) payload.get('Payment_Term__r');

            if (paymentData != null) {
                newOrder.Payment_Term__c = buscarRelacionamento(
                    Order.Payment_Term__c,
                    paymentData.get('ExternalId__c')
                );
            }

            Map<String, Object> pricebookData =
                (Map<String, Object>) payload.get('Pricebook2');

            if (pricebookData != null) {
                newOrder.Pricebook2Id = buscarRelacionamento(
                    Order.Pricebook2Id,
                    pricebookData.get('ExternalId__c')
                );
            }

            insert newOrder;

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
                ' | Linha: ' + e.getLineNumber();

            responseBody = JSON.serialize(
                new Map<String, String>{
                    'status' => 'error',
                    'message' => mensagemErro
                }
            );

            res.statusCode = statusCode;
            res.responseBody = Blob.valueOf(responseBody);

        } finally {
            registrarLog(req.requestURI, req.httpMethod, requestBody, responseBody, statusCode, mensagemErro);
        }
    }

    private static Id buscarRelacionamento(Schema.SObjectField lookupField, Object externalId) {
        if (externalId == null) {
            throw new CalloutException('ExternalId__c não informado para o relacionamento.');
        }

        List<Schema.SObjectType> relatedTypes = lookupField.getDescribe().getReferenceTo();

        if (relatedTypes.isEmpty()) {
            throw new CalloutException('Relacionamento inválido: ' + lookupField.getDescribe().getName());
        }

        String objectName = relatedTypes[0].getDescribe().getName();

        Map<String, Schema.SObjectField> fields = relatedTypes[0].getDescribe().fields.getMap();

        if (!fields.containsKey('ExternalId__c')) {
            throw new CalloutException('O objeto ' + objectName + ' não possui o campo ExternalId__c.');
        }

        String externalIdValue = String.valueOf(externalId);

        String query =
            'SELECT Id FROM ' + objectName +
            ' WHERE ExternalId__c = :externalIdValue LIMIT 1';

        List<SObject> records = Database.query(query);

        if (records.isEmpty()) {
            throw new CalloutException('Registro não encontrado: ' + objectName + ' | ExternalId: ' + externalIdValue);
        }

        return records[0].Id;
    }

    private static void registrarLog(String endpoint, String metodo, String requestBody, String responseBody, Integer statusCode, String mensagemErro) {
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
