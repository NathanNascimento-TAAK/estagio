public without sharing class GoalBatch implements Database.Batchable<SObject>, Database.Stateful , Schedulable {
    //record types
    private static final String rtPerformance = 'Performance';
    private static final String rtProduct = 'Product';
    private static final String rtProductHierarchy = 'Product_Hierarchy';
    private static final String rtPaymentTerm = 'Payment_Term';
    //lista de status
    private static final Set<String> realizedStatus = new Set<String>{'Realized'};
    private static final Set<String> negotiatedStatuses = new Set<String>{'Draft', 'In Approval', 'Actived', 'Integrated'};
    //mapas de valor por vendedor
    private Map<Id, Decimal> salesBySeller = new Map<Id, Decimal>();
    private Map<Id, Decimal> realizedByItem = new Map<Id, Decimal>();
    private Map<Id, Decimal> negotiatedByItem = new Map<Id, Decimal>();

    //func para gerar keys
    private static String getGoalKey(Id sellerId, Integer year) {
        return String.valueOf(sellerId) + '-' + String.valueOf(year);
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Integer currentYear = Date.today().year();
        Set<Id> sellers = new Set<Id>();
        for(Goal__c goal : [SELECT Seller__c FROM Goal__c WHERE Year__c = :currentYear]) {
            sellers.add(goal.Seller__c);
        }
        Date startYear = Date.newInstance(currentYear, 1, 1);
        Date endYear = Date.newInstance(currentYear + 1, 1, 1);
        return Database.getQueryLocator([
            SELECT Id, 
                   OwnerId, 
                   Status, 
                   EffectiveDate, 
                   Payment_Term__c, 
                   TotalAmount, 
                   (
                       SELECT Id,
                              Product2Id,
                              Product2.Product_Hierarchy__c,
                              TotalPrice
                       FROM OrderItems
                   )
            FROM Order
            WHERE OwnerId IN :sellers
            AND EffectiveDate >= :startYear
            AND EffectiveDate < :endYear
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Order> scope) {

        if (scope.isEmpty()) return;

        Set<Id> sellerIds = new Set<Id>();
        Set<Id> goalIds = new Set<Id>();

        Map<String, List<Goal__c>> goalsBySellerYear = new Map<String, List<Goal__c>>();
        Integer currentYear = Date.today().year();
        List<Goal__c> allGoals = [SELECT Id, Year__c, Seller__c FROM Goal__c WHERE Year__c = :currentYear];
        for (Goal__c goal : allGoals) {

            sellerIds.add(goal.Seller__c);
            goalIds.add(goal.Id);

            Integer goalYear = Integer.valueOf(goal.Year__c);

            String key = getGoalKey(goal.Seller__c, goalYear);

            if (!goalsBySellerYear.containsKey(key)) {
                goalsBySellerYear.put(key, new List<Goal__c>());
            }
            goalsBySellerYear.get(key).add(goal);
        }

        List<Goal_Item__c> goalItems = [
            SELECT Id,
                   Goal__c,
                   RecordType.DeveloperName,
                   Meta_Value__c,
                   Realized_Value__c,
                   Negotiated_Value__c,
                   Percent_Reached__c,
                   Commission_Percent_Meta__c,
                   Meta_Product__c,
                   Meta_Product_Hierarchy__c,
                   Meta_Payment_Term__c
            FROM Goal_Item__c
            WHERE Goal__c IN :goalIds
        ];

        Map<Id, List<Goal_Item__c>> itemsByGoal = new Map<Id, List<Goal_Item__c>>();

        for (Goal_Item__c item : goalItems) {
            if (!itemsByGoal.containsKey(item.Goal__c)) {
                itemsByGoal.put(item.Goal__c, new List<Goal_Item__c>());
            }

            itemsByGoal.get(item.Goal__c).add(item);
            if(!realizedByItem.containsKey(item.Id)) realizedByItem.put(item.Id, 0);
            if(!negotiatedByItem.containsKey(item.Id)) negotiatedByItem.put(item.Id, 0);
        }

        for (Id sellerId : sellerIds) {
            if(!salesBySeller.containsKey(sellerId)) salesBySeller.put(sellerId, 0);
        }

        for (Order ord : scope) {
            Decimal orderAmount = ord.TotalAmount == null ? 0 : ord.TotalAmount;

            if (realizedStatus.contains(ord.Status)) {
                salesBySeller.put(ord.OwnerId, salesBySeller.get(ord.OwnerId) + orderAmount);
            }

            String key = getGoalKey(ord.OwnerId, ord.EffectiveDate.year());

            if (!goalsBySellerYear.containsKey(key)) continue;

            Boolean isRealized = realizedStatus.contains(ord.Status);

            Boolean isNegotiated = negotiatedStatuses.contains(ord.Status);

            if (!isRealized && !isNegotiated) continue;

            List<Goal__c> sellerGoals = goalsBySellerYear.get(key);

            for (Goal__c goal : sellerGoals) {
                List<Goal_Item__c> items = itemsByGoal.get(goal.Id);
                
                if (items == null) {
                    continue;
                }

                for (Goal_Item__c item : items) {
                    Decimal valueToAdd = 0;

                    String recordType = item.RecordType.DeveloperName;

                    if (recordType == rtPerformance) {
                        valueToAdd = orderAmount;
                    }

                    else if (recordType == rtPaymentTerm) {
                        if (item.Meta_Payment_Term__c != null && item.Meta_Payment_Term__c == ord.Payment_Term__c) {
                            valueToAdd = orderAmount;
                        }
                    }

                    else if (recordType == rtProduct || recordType == rtProductHierarchy) {
                        for (OrderItem oi : ord.OrderItems) {
                            if (recordType == rtProduct && item.Meta_Product__c == oi.Product2Id) {
                                valueToAdd += oi.TotalPrice == null ? 0 : oi.TotalPrice;
                            }

                            else if (recordType == rtProductHierarchy && item.Meta_Product_Hierarchy__c != null && oi.Product2 != null && item.Meta_Product_Hierarchy__c == oi.Product2.Product_Hierarchy__c) {
                                valueToAdd += oi.TotalPrice == null ? 0 : oi.TotalPrice;
                            }
                        }
                    }

                    if (isRealized) {
                        realizedByItem.put(item.Id, realizedByItem.get(item.Id) + valueToAdd);
                    }

                    else if (isNegotiated) {
                        negotiatedByItem.put(item.Id, negotiatedByItem.get(item.Id) + valueToAdd);
                    }
                }
            }
        }

        List<Goal_Item__c> itemsToUpdate = new List<Goal_Item__c>();

        for (Goal_Item__c item : goalItems) {
            item.Realized_Value__c = realizedByItem.get(item.Id);

            item.Negotiated_Value__c = negotiatedByItem.get(item.Id);

            if (item.Meta_Value__c != null && item.Realized_Value__c >= item.Meta_Value__c) {
                item.Percent_Reached__c = item.Commission_Percent_Meta__c;
            } else {
                item.Percent_Reached__c = 0;
            }
            itemsToUpdate.add(item);
        }

        if (!itemsToUpdate.isEmpty()) {
            update as System itemsToUpdate;
        }

        List<Goal__c> goalsToUpdate = new List<Goal__c>();

        for (Goal__c goal : allGoals) {
            goal.Sales_Value__c = salesBySeller.containsKey(goal.Seller__c) ? salesBySeller.get(goal.Seller__c) : 0;
            goalsToUpdate.add(goal);
        }

        if (!goalsToUpdate.isEmpty()) {
            update goalsToUpdate;
        }
    }

    public void execute(SchedulableContext sc) {
        Database.executeBatch(new GoalBatch(), 100);
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Atualização das metas concluída!');
    }

}