
@IsTest
private class OrderExternalAPITest {
/*
    /**
     * Mock para simular respostas HTTP.

    private class OrderCalloutMock implements HttpCalloutMock {

        private Integer statusCode;
        private String responseBody;
        private String status;

        public OrderCalloutMock(Integer statusCode, String responseBody) {
            this.statusCode = statusCode;
            this.responseBody = responseBody;
            this.status = 'Mock Response';
        }

        public HttpResponse respond(HttpRequest request) {

            HttpResponse response = new HttpResponse();

            response.setStatusCode(statusCode);
            response.setStatus(status);
            response.setBody(responseBody);

            return response;
        }
    }

    /**
     * Dados básicos para os testes.
     
    @TestSetup
    static void setup() {
        Country__c country = new Country__c(
            Name = 'Brasil'
        );

        insert country;

        State__c state = new State__c(
            Name = 'São Paulo',
            Country__c = country.Id,
            Sigla__c = 'SP'
        );

        insert state;

        City__c city = new City__c(
            Name = 'São Paulo',
            State__c = state.Id,
            IBGE_Code__c = 3550308
        );

        insert city;

        Account_Group__c accGroup = new Account_Group__c(
            Name = 'Grupo Teste'
        );

        insert accGroup;

        Account acc = new Account(
            Name = 'Conta Teste',
            Account_Group__c = accGroup.Id,
            CNPJ__c = '12.345.678/0001-95',
            ExternalId__c = '1'
        );

        insert acc;

        Account_Address__c accAddress = new Account_Address__c(
            Name = 'Endereço Teste',
            Street_Address__c = 'Rua Teste, 123',
            City__c = city.Id,
            CEP__c = '12345-678',
            District__c = 'Bairro Teste',
            Account__c = acc.Id,
            ExternalId__c = '1'
        );

        insert accAddress;

        Id standardPricebookId = Test.getStandardPricebookId();
        Product_Hierarchy__c productHierarchy = new Product_Hierarchy__c(Name = 'Test hierarchy');
        insert productHierarchy;
        Product2 product = new Product2(
            Name = 'Produto Teste',
            Product_Hierarchy__c = productHierarchy.Id,
            IsActive = true
        );

        insert product;

        PricebookEntry pbe = new PricebookEntry(
            Pricebook2Id = standardPricebookId,
            Product2Id = product.Id,
            UnitPrice = 100,
            IsActive = true
        );

        insert pbe;

        Distribution_Center__c dc = new Distribution_Center__c(
            Name = 'Centro de Distribuição Teste',
            ExternalId__c = '1'
        );

        insert dc;

        Payment_Term__c pt = new Payment_Term__c(
            Name = 'Debito',
            ExternalId__c = '1'
        );

        insert pt;
        
        Order ord = new Order(
            AccountId = acc.Id,
            EffectiveDate = Date.today(),
            Status = 'Draft',
            Pricebook2Id = standardPricebookId,
            ExternalId__c = '12345',
            Distribution_Center__c = dc.Id,
            Account_Address__c = accAddress.Id,
            Payment_Term__c = pt.Id
        );

        insert ord;

        OrderItem item = new OrderItem(
            OrderId = ord.Id,
            PricebookEntryId = pbe.Id,
            Quantity = 2,
            UnitPrice = 100,
            ExternalId__c = 'ITEM001'
        );

        insert item;
    }

    /**
     * GET - Sucesso.
     
    @IsTest
    static void testGetExternalOrderSuccess() {

        String responseBody =
            '{"records":[' +
                '{' +
                    '"Id":"801000000000001AAA",' +
                    '"Name":"00000123",' +
                    '"ExternalId__c":"12345"' +
                '}' +
            ']}';

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/externalOrder/';
        req.httpMethod = 'GET';
        req.params.put('externalId', '12345');

        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(
            HttpCalloutMock.class,
            new OrderCalloutMock(200, responseBody)
        );

        Test.startTest();

        Order result = OrderExternalAPI.getExternalOrder();

        Test.stopTest();

        System.assertNotEquals(null, result);
        System.assertEquals('00000123', result.Name);
        System.assertEquals('12345', result.ExternalId__c);

        List<Integration_Log__c> logs = [
            SELECT Id, Status__c, Endpoint__c, Payload_Out__c
            FROM Integration_Log__c
        ];

        System.assertEquals(1, logs.size());
        System.assertEquals('200 - Mock Response', logs[0].Status__c);
    }

    /**
     * GET - Nenhum registro encontrado.
     
    @IsTest
    static void testGetExternalOrderEmpty() {

        String responseBody = '{"records":[]}';

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/externalOrder/';
        req.httpMethod = 'GET';
        req.params.put('externalId', '99999');

        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(
            HttpCalloutMock.class,
            new OrderCalloutMock(200, responseBody)
        );

        Test.startTest();

        Order result = OrderExternalAPI.getExternalOrder();

        Test.stopTest();

        System.assertEquals(null, result);
    }

    /**
     * GET - ExternalId não informado.
     
    @IsTest
    static void testGetExternalOrderWithoutExternalId() {

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/externalOrder/';
        req.httpMethod = 'GET';

        RestContext.request = req;
        RestContext.response = res;

        Test.startTest();

        Boolean exceptionThrown = false;

        try {
            OrderExternalAPI.getExternalOrder();
        } catch (CalloutException e) {
            exceptionThrown = true;
            System.assert(
                e.getMessage().contains('ExternalId parameter is required')
            );
        }

        Test.stopTest();

        System.assertEquals(true, exceptionThrown);
    }

    /**
     * GET - Erro HTTP.
     
    @IsTest
    static void testGetExternalOrderError() {

        RestRequest req = new RestRequest();
        RestResponse res = new RestResponse();

        req.requestURI = '/services/apexrest/externalOrder/';
        req.httpMethod = 'GET';
        req.params.put('externalId', '12345');

        RestContext.request = req;
        RestContext.response = res;

        Test.setMock(
            HttpCalloutMock.class,
            new OrderCalloutMock(
                500,
                '{"error":"Internal Server Error"}'
            )
        );

        Test.startTest();

        Boolean exceptionThrown = false;

        try {
            OrderExternalAPI.getExternalOrder();
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }

        Test.stopTest();

        System.assertEquals(true, exceptionThrown);

        List<Integration_Log__c> logs = [
            SELECT Id, Status__c, Error_Message__c
            FROM Integration_Log__c
        ];

        System.assertEquals(1, logs.size());
        System.assertEquals('500 - Mock Response', logs[0].Status__c);
        System.assertNotEquals(null, logs[0].Error_Message__c);
    }

    /**
     * POST - Sucesso HTTP 200.
     
    @IsTest
    static void testSendOrderSuccess200() {

        Order ord = [
            SELECT Id
            FROM Order
            LIMIT 1
        ];

        Test.setMock(
            HttpCalloutMock.class,
            new OrderCalloutMock(
                200,
                '{"success":true,"message":"Order received"}'
            )
        );

        Test.startTest();

        String result = OrderExternalAPI.sendOrder(
            ord.Id,
            '12345'
        );

        Test.stopTest();

        System.assert(
            result.contains('Order sent successfully')
        );

        List<Integration_Log__c> logs = [
            SELECT Id, Status__c, Endpoint__c,
                   Payload_In__c, Payload_Out__c
            FROM Integration_Log__c
        ];

        System.assertEquals(1, logs.size());
        System.assertEquals('200 - Mock Response', logs[0].Status__c);
        System.assertNotEquals(null, logs[0].Payload_In__c);
        System.assertNotEquals(null, logs[0].Payload_Out__c);
    }

    /**
     * POST - Sucesso HTTP 201.
     
    @IsTest
    static void testSendOrderSuccess201() {

        Order ord = [
            SELECT Id
            FROM Order
            LIMIT 1
        ];

        Test.setMock(
            HttpCalloutMock.class,
            new OrderCalloutMock(
                201,
                '{"success":true,"id":"12345"}'
            )
        );

        Test.startTest();

        String result = OrderExternalAPI.sendOrder(
            ord.Id,
            '12345'
        );

        Test.stopTest();

        System.assert(
            result.contains('Order sent successfully')
        );
    }

    /**
     * POST - Erro HTTP.
     
    @IsTest
    static void testSendOrderError() {

        Order ord = [
            SELECT Id
            FROM Order
            LIMIT 1
        ];

        Test.setMock(
            HttpCalloutMock.class,
            new OrderCalloutMock(
                400,
                '{"error":"Invalid order"}'
            )
        );

        Test.startTest();

        String result = OrderExternalAPI.sendOrder(
            ord.Id,
            '12345'
        );

        Test.stopTest();

        System.assert(
            result.contains('Failed to send order')
        );

        List<Integration_Log__c> logs = [
            SELECT Id, Status__c, Error_Message__c
            FROM Integration_Log__c
        ];

        System.assertEquals(1, logs.size());
        System.assertEquals('400 - Mock Response', logs[0].Status__c);
        System.assertNotEquals(null, logs[0].Error_Message__c);
        */
    
}
