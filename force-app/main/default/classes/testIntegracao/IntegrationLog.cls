public with sharing class IntegrationLog {
	private static final Integer FIELD_MAX_LENGTH = 4000;

	public static Id createLog(
		String integrationName,
		List<String> externalIdList,
		String direction,
		String payloadIn,
		String payloadOut,
		String errorMessage,
		String endpoint,
		Integer statusCode,
		Boolean hasErrors,
		Boolean hasDeleted
	) {
		if (String.isBlank(endpoint)) {
			throw new IntegrationLogException(
				'An endpoint is required to create an integration log.'
			);
		}

		Boolean isSuccessful =
			!hasErrors &&
			statusCode != null &&
			statusCode >= 200 &&
			statusCode < 300;
		Integration_Log__c logRecord = new Integration_Log__c(
			Endpoint__c = truncate(endpoint, 255),
			Status__c = truncate(
				direction +
					' - ' +
					String.valueOf(statusCode) +
					' - ' +
					(isSuccessful ? 'Success' : 'Error') +
					(hasDeleted == true ? ' - Items removed' : ''),
				120
			),
			Execution_Date__c = System.now(),
			Payload_In__c = truncate(payloadIn, FIELD_MAX_LENGTH),
			Payload_Out__c = truncate(payloadOut, FIELD_MAX_LENGTH),
			Error_Message__c = truncate(errorMessage, FIELD_MAX_LENGTH)
		);
		insert logRecord;
		return logRecord.Id;
	}

	private static String truncate(String value, Integer maxLength) {
		if (value == null || value.length() <= maxLength) {
			return value;
		}
		return value.substring(0, maxLength);
	}

	public class IntegrationLogException extends Exception {}
}
