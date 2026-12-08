@IsTest
public with sharing class IntegrationLogTest {
	@IsTest
	public static void createLogTest() {
		Test.startTest();
		Id logId = IntegrationLog.createLog(
			'Order',
			new List<String>{ '1000', '1001' },
			'Inbound',
			'{"orders":[]}',
			'[]',
			'',
			'/services/apexrest/upsertOrder',
			200,
			false,
			false
		);
		Test.stopTest();

		Integration_Log__c logRecord = [
			SELECT Endpoint__c, Payload_In__c, Payload_Out__c, Status__c
			FROM Integration_Log__c
			WHERE Id = :logId
		];
		System.assertEquals(
			'/services/apexrest/upsertOrder',
			logRecord.Endpoint__c
		);
		System.assertEquals('{"orders":[]}', logRecord.Payload_In__c);
		System.assertEquals('[]', logRecord.Payload_Out__c);
		System.assert(logRecord.Status__c.contains('Success'));
	}

	@IsTest
	public static void createLogTruncatesLongPayload() {
		String largePayload = '';
		for (Integer i = 0; i < 5000; i++) {
			largePayload += 'x';
		}

		Id logId = IntegrationLog.createLog(
			'Order',
			new List<String>(),
			'Outbound',
			largePayload,
			'',
			'',
			'callout:Eduardo_Eu/services/apexrest/upsertOrder',
			200,
			false,
			false
		);
		Integration_Log__c logRecord = [
			SELECT Payload_In__c
			FROM Integration_Log__c
			WHERE Id = :logId
		];
		System.assertEquals(4000, logRecord.Payload_In__c.length());
	}
}
