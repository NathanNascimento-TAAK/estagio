@RestResource(urlMapping='/sendOrders/*')
global with sharing class SendOrdersAPI {
    @HttpPost
    global static DataIntegrationFields.CalloutResponse sendOrders(List<String> orderIds) {
        if(orderIds == null || orderIds.isEmpty()) {
            throw new AuraHandledException('No order IDs provided for sending.');
        }
        return CalloutOrder.executeCalloutOrder(orderIds);
    }
}