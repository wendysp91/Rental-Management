// Fabrica centralizada de datos de prueba.
// Ventaja: si cambias un campo requerido, lo cambias aqui y todos los tests se actualizan.
@IsTest
public class TestDataFactory {
  public static Property__c createProperty(String status, Decimal monthlyRent) {
    Property__c prop = new Property__c(
      Name = 'Test Property - ' + status,
      Status__c = status,
      MonthlyRent__c = monthlyRent,
      Type__c = 'Apartment',
      Address__c = '123 Main St, Test City'
    );
    insert prop;
    return prop;
  }

  public static Contact createApplicant(String lastName) {
    Contact c = new Contact(
      LastName = lastName,
      Email = lastName.toLowerCase().replace(' ', '') + '@test.com',
      Phone = '555-0100'
    );
    insert c;
    return c;
  }

  public static RentalApplication__c createApplication(
    Id propertyId,
    Id applicantId,
    Decimal creditScore,
    Decimal monthlyIncome
  ) {
    RentalApplication__c app = new RentalApplication__c(
      Property__c = propertyId,
      Applicant__c = applicantId,
      CreditScore__c = creditScore,
      MonthlyIncome__c = monthlyIncome
    );
    insert app;
    return app;
  }

  public static Lease__c createLease(
    Id propertyId,
    Id tenantId,
    Date startDate,
    Date endDate,
    String status
  ) {
    Lease__c lease = new Lease__c(
      Property__c = propertyId,
      Tenant__c = tenantId,
      StartDate__c = startDate,
      EndDate__c = endDate,
      MonthlyRent__c = 1500,
      Status__c = status
    );
    insert lease;
    return lease;
  }
}
