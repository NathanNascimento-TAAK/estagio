
@IsTest
private class GoalBatchTest {

    private static Id getRecordTypeId(String developerName) {
        Map<String, Schema.RecordTypeInfo> recordTypes = Schema.SObjectType.Goal_Item__c.getRecordTypeInfosByDeveloperName();

        System.assert(recordTypes.containsKey(developerName), 'Record Type não encontrado: ' + developerName);

        return recordTypes.get(developerName).getRecordTypeId();
    }

    private static Map<String, Id> createTestData() {

        Map<String, Id> ids = new Map<String, Id>();

        Id sellerId = UserInfo.getUserId();

        Account_Group__c accGp = new Account_Group__c(
            Name = 'Grupo teste'
        );
        
        insert accGp;

        Account account = new Account(
            Name = 'Conta de Teste',
            Account_Group__c = accGp.Id,
            CNPJ__c = '11.111.111/0001-11'
        );

        insert account;

        Product_Hierarchy__c prodHierarchy = new Product_Hierarchy__c(
            Name = 'Hierarquia de Teste'
        );

        insert prodHierarchy;
        
        Product2 product = new Product2(
            Name = 'Produto de Teste',
            Product_Hierarchy__c = prodHierarchy.Id,
            IsActive = true
        );

        insert product;

        Id standardPricebookId = Test.getStandardPricebookId();

        PricebookEntry entry = new PricebookEntry(
            Pricebook2Id = standardPricebookId,
            Product2Id = product.Id,
            UnitPrice = 50,
            IsActive = true
        );

        insert entry;

        Goal__c goal = new Goal__c(
            Seller__c = sellerId,
            Year__c = Date.today().year()
        );
        insert goal;

        Goal_Item__c performanceItem = new Goal_Item__c(
            Goal__c = goal.Id,
            RecordTypeId = getRecordTypeId('Performance'),
            Meta_Value__c = 100,
            Commission_Percent_Meta__c = 0.05
        );

        Goal_Item__c productItem = new Goal_Item__c(
            Goal__c = goal.Id,
            RecordTypeId = getRecordTypeId('Product'),
            Meta_Value__c = 500,
            Meta_Product__c = product.Id,
            Commission_Percent_Meta__c = 0.10
        );

        insert new List<Goal_Item__c>{
            performanceItem,
            productItem
        };

        Payment_Term__c pt = new Payment_Term__c(
            Name = 'Crédito'
        );

        insert pt;

        Country__c country = new Country__c(Name = 'Test country');
        insert country;
        State__c state = new State__c(Name = 'Test state', Sigla__c = 'TS', Country__c = country.Id);
        insert state;
        City__c city = new City__c(Name = 'Test city', IBGE_Code__c = 1234567, State__c = state.Id);
        insert city;

        Account_Address__c accAd = new Account_Address__c(
            CEP__c = '05181-300',
            Account__c = account.Id,
            City__c = city.Id,
            District__c = 'jarajas',
            Street_Address__c = 'em dois mil six seven'
        );

        insert accAd;

        Order realizedOrder = new Order(
            AccountId = account.Id,
            OwnerId = sellerId,
            EffectiveDate = Date.today(),
            Status = 'Draft',
            Pricebook2Id = standardPricebookId,
            Payment_Term__c = pt.Id,
            Account_Address__c = accAd.Id
        );

        insert realizedOrder;

        OrderItem item = new OrderItem(
            OrderId = realizedOrder.Id,
            PricebookEntryId = entry.Id,
            Product2Id = product.Id,
            Quantity = 3,
            UnitPrice = 100
        );

        insert item;

        realizedOrder.Status = 'Realized';

        update realizedOrder;
        
        Order negotiatedOrder = new Order(
            AccountId = account.Id,
            OwnerId = sellerId,
            EffectiveDate = Date.today(),
            Status = 'Draft',
            Pricebook2Id = standardPricebookId,
            Payment_Term__c = pt.Id,
            Account_Address__c = accAd.Id
        );

        insert negotiatedOrder;

        OrderItem negotiatedOrderItem = new OrderItem(
            OrderId = negotiatedOrder.Id,
            PricebookEntryId = entry.Id,
            Product2Id = product.Id,
            Quantity = 2,
            UnitPrice = 50
        );

        insert negotiatedOrderItem;

        ids.put('GoalId', goal.Id);
        ids.put('PerformanceItemId', performanceItem.Id);
        ids.put('ProductItemId', productItem.Id);
        ids.put('RealizedOrderId', realizedOrder.Id);
        ids.put('NegotiatedOrderId', negotiatedOrder.Id);

        return ids;
    }

    @IsTest
    static void testGoalBatchCalculations() {

        Test.startTest();

        Map<String, Id> ids = createTestData();

        Database.executeBatch(new GoalBatch(), 50);

        Test.stopTest();

        List<Goal_Item__c> updatedItems = [
            SELECT Id,
                   Realized_Value__c,
                   Negotiated_Value__c,
                   Percent_Reached__c
            FROM Goal_Item__c
            WHERE Goal__c = :ids.get('GoalId')
        ];

        Map<Id, Goal_Item__c> itemsById =
            new Map<Id, Goal_Item__c>(updatedItems);

        Goal_Item__c performanceItem =
            itemsById.get(ids.get('PerformanceItemId'));

        Goal_Item__c productItem =
            itemsById.get(ids.get('ProductItemId'));

        for(Order ord : [SELECT TotalAmount FROM Order]) {
            System.debug('Total da order: ' + ord.TotalAmount);
        }

        System.assertEquals(
            300,
            performanceItem.Realized_Value__c,
            'O valor realizado de Performance deveria ser 100.'
        );

        System.assertEquals(
            100,
            performanceItem.Negotiated_Value__c,
            'O valor negociado de Performance deveria ser 50.'
        );

        System.assertEquals(
            300,
            productItem.Realized_Value__c,
            'O valor realizado do produto deveria ser 100.'
        );

        System.assertEquals(
            100,
            productItem.Negotiated_Value__c,
            'O valor negociado do produto deveria ser 50.'
        );

        System.assertEquals(
            0.05,
            performanceItem.Percent_Reached__c
        );

        System.assertEquals(
            0,
            productItem.Percent_Reached__c
        );

        Goal__c updatedGoal = [
            SELECT Sales_Value__c
            FROM Goal__c
            WHERE Id = :ids.get('GoalId')
        ];

        System.assertEquals(
            300,
            updatedGoal.Sales_Value__c,
            'O faturamento deve considerar somente pedidos Realized.'
        );
    }

    @IsTest
    static void testGoalBatchSchedulable() {

        createTestData();

        Test.startTest();

        String jobId = System.schedule(
            'Teste Agendamento GoalBatch',
            '0 0 9 ? * MON-FRI',
            new GoalBatch()
        );

        Test.stopTest();

        System.assertNotEquals(
            null,
            jobId,
            'O agendamento deveria retornar um ID.'
        );

        CronTrigger scheduledJob = [
            SELECT Id, CronExpression
            FROM CronTrigger
            WHERE Id = :jobId
        ];

        System.assertEquals(
            '0 0 9 ? * MON-FRI',
            scheduledJob.CronExpression
        );
    }
}
