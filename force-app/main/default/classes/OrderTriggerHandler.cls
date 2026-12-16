public with sharing class OrderTriggerHandler extends TriggerHandler {
    public override void beforeUpdate() {
        Map<Id, Order> oldOrders = (Map<Id, Order>) Trigger.oldMap;
        List<String> sendOrderIds = new List<String>();
        for(Order newOrder : (List<Order>) Trigger.new) {
            Order oldOrder = oldOrders.get(newOrder.Id);
            if(oldOrder.Status == 'Activated') {
                newOrder.addError('Não é possivel alterar um pedido já ativo!');
            }
            else if(newOrder.AccountId != oldOrder.AccountId) {
                newOrder.addError('Não é possivel alterar a conta do pedido após sua criação');
            }
            else if(newOrder.Status == 'Aprovado' && oldOrder.Status != 'Aprovado') {
                sendOrderIds.add(newOrder.Id);
            }
        }
        if(!sendOrderIds.isEmpty()) {
            DataIntegrationFields.CalloutResponse result = CalloutOrder.executeCalloutOrder(sendOrderIds);
            if(result.hasError) {
                for(Order newOrder : (List<Order>) Trigger.new) {
                    if(sendOrderIds.contains(newOrder.Id)) {
                        newOrder.Status = 'Erro_Na_Integracao';
                        newOrder.addError('Erro ao enviar pedido para o ERP: ' + result.errorMessage);  
                    }
                }
            }
            else {
                for(Order newOrder : (List<Order>) Trigger.new) {
                    if(sendOrderIds.contains(newOrder.Id)) {
                        newOrder.Status = 'Integrado';
                    }
                }
            }
        }
    }
}