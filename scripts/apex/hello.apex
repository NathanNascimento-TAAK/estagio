List<Goal__c> allGoals = new List<Goal__c>();

for(Goal__c goal : [SELECT Id, Sales_Value__c FROM Goal__c]) {
    goal.Sales_Value__c = 0;
    allGoals.add(goal);
}

update allGoals;

List<Goal_Item__c> allGoalItems = new List<Goal_Item__c>();

for(Goal_Item__c goalItem : [SELECT Id, Negotiated_Value__c, Percent_Reached__c, Realized_Value__c FROM Goal_Item__c]) {
    goalItem.Percent_Reached__c = 0;
    goalItem.Negotiated_Value__c = 0;
    goalItem.Realized_Value__c = 0;
    allGoalItems.add(goalItem);
}

update allGoalItems;