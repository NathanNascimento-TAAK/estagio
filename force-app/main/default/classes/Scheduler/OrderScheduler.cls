public with sharing class OrderScheduler implements Schedulable{
    public void execute(SchedulableContext sc) {
        OrderBatch orderBatch = new OrderBatch();
        Database.executeBatch(orderBatch, 10);
    }
}