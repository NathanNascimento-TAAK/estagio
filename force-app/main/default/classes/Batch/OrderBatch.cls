public with sharing class OrderBatch implements Database.Batchable<SObject>, Database.Stateful {
    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date dateSixMonthsAgo = System.today().addMonths(-6);
        return Database.getQueryLocator([SELECT Id FROM Order WHERE LastModifiedDate <= :dateSixMonthsAgo]);
    }

    public void execute(Database.BatchableContext bc, List<Order> scope) {
        delete scope;
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Pedidos antigos foram excluídos com sucesso.');
    }
}