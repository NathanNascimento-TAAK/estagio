public with sharing class OrderTriggerHandler extends TriggerHandler {
    public override void beforeUpdate() {
        
        Map<Id, Order> oldOrders = (Map<Id, Order>) Trigger.oldMap;

        for(Order newOrder : (List<Order>) Trigger.new) {
            Order oldOrder = oldOrders.get(newOrder.Id);
            /*if(oldOrder.Status == 'Actived') {
                newOrder.addError('Não é possivel alterar um pedido já ativo!');
            }
            else */if(newOrder.AccountId != oldOrder.AccountId) {
                newOrder.addError('Não é possivel alterar a conta do pedido após sua criação');
            }
        }
    }

    public override void afterUpdate() {
        Map<Id, Order> oldOrders = (Map<Id, Order>) Trigger.oldMap;
        List<Id> sendOrderIds = new List<Id>();
        for(Order newOrder : (List<Order>) Trigger.new) {
            Order oldOrder = oldOrders.get(newOrder.Id);
            if(oldOrder.Status != 'Activated' && newOrder.Status == 'Activated') {
                sendOrderIds.add(newOrder.Id);
            }
        }

    }
}