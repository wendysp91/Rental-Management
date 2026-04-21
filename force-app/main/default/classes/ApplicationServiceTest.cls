// ============================================================
// TESTS QUE VALIDAN COMPORTAMIENTO — no solo coverage
// ============================================================
// Principio TDD: escribe el test ANTES que el codigo.
// Cada test sigue el patron: ARRANGE -> ACT -> ASSERT
//
// Un buen test responde: "si este comportamiento dejara de funcionar,
// el test fallaria?" Si la respuesta es no, el test no sirve.
//
// Nombres de metodos: [escenario]_[resultado esperado]
// ============================================================
@IsTest
public class ApplicationServiceTest {
  // ----------------------------------------------------------
  // TEST 1: Flujo feliz — aprobar crea Lease y marca propiedad como Rented
  // ----------------------------------------------------------
  @IsTest
  static void whenApplicationApproved_leaseShouldBeCreatedAndPropertyMarkedRented() {
    // ARRANGE: propiedad disponible con renta $2000, solicitante con ingresos 3.5x
    Property__c property = TestDataFactory.createProperty('Available', 2000);
    Contact applicant = TestDataFactory.createApplicant('Rodriguez');
    RentalApplication__c app = TestDataFactory.createApplication(
      property.Id,
      applicant.Id,
      720,
      7000
    );

    // ACT: cambiar estado a Approved
    Test.startTest();
    app.Status__c = 'Approved';
    update app;
    Test.stopTest();

    // ASSERT: verificar que se creo exactamente 1 Lease activo
    List<Lease__c> leases = [
      SELECT Id, Status__c, Tenant__c, StartDate__c, EndDate__c
      FROM Lease__c
      WHERE Property__c = :property.Id
    ];
    Assert.areEqual(1, leases.size(), 'Se debe crear exactamente un Lease');
    Assert.areEqual(
      'Active',
      leases[0].Status__c,
      'El Lease debe estar Active'
    );
    Assert.areEqual(
      applicant.Id,
      leases[0].Tenant__c,
      'El Lease debe pertenecer al solicitante'
    );
    Assert.areEqual(
      Date.today().addYears(1),
      leases[0].EndDate__c,
      'El Lease debe durar 1 año'
    );

    // ASSERT: la propiedad ya no esta disponible
    Property__c updatedProp = [
      SELECT Status__c
      FROM Property__c
      WHERE Id = :property.Id
    ];
    Assert.areEqual(
      'Rented',
      updatedProp.Status__c,
      'La propiedad debe quedar como Rented'
    );
  }

  // ----------------------------------------------------------
  // TEST 2: Al aprobar uno, los demas solicitantes de la misma propiedad son rechazados
  // ----------------------------------------------------------
  @IsTest
  static void whenApplicationApproved_otherApplicantsForSamePropertyShouldBeRejected() {
    // ARRANGE: 3 solicitantes para la misma propiedad
    Property__c property = TestDataFactory.createProperty('Available', 2000);
    Contact winner = TestDataFactory.createApplicant('Fernandez');
    Contact loser1 = TestDataFactory.createApplicant('Garcia');
    Contact loser2 = TestDataFactory.createApplicant('Morales');

    RentalApplication__c winnerApp = TestDataFactory.createApplication(
      property.Id,
      winner.Id,
      750,
      8000
    );
    RentalApplication__c loser1App = TestDataFactory.createApplication(
      property.Id,
      loser1.Id,
      680,
      6500
    );
    RentalApplication__c loser2App = TestDataFactory.createApplication(
      property.Id,
      loser2.Id,
      700,
      7000
    );

    // ACT: aprobar solo uno
    Test.startTest();
    winnerApp.Status__c = 'Approved';
    update winnerApp;
    Test.stopTest();

    // ASSERT: las otras 2 aplicaciones deben ser rechazadas
    List<RentalApplication__c> losers = [
      SELECT Id, Status__c, RejectionReason__c
      FROM RentalApplication__c
      WHERE Id IN (:loser1App.Id, :loser2App.Id)
    ];
    Assert.areEqual(2, losers.size());
    for (RentalApplication__c loser : losers) {
      Assert.areEqual(
        'Rejected',
        loser.Status__c,
        'Las otras aplicaciones deben quedar Rejected'
      );
      Assert.isTrue(
        loser.RejectionReason__c.contains('Another applicant was approved'),
        'La razon de rechazo debe explicar por que'
      );
    }
  }

  // ----------------------------------------------------------
  // TEST 3: Si se rechaza la ULTIMA aplicacion abierta, la propiedad queda Available
  // ----------------------------------------------------------
  @IsTest
  static void whenLastOpenApplicationRejected_propertyShouldBecomeAvailable() {
    // ARRANGE: propiedad con una sola aplicacion en revision
    Property__c property = TestDataFactory.createProperty('Under Review', 1500);
    Contact applicant = TestDataFactory.createApplicant('Diaz');
    RentalApplication__c app = TestDataFactory.createApplication(
      property.Id,
      applicant.Id,
      500,
      3000
    );
    // Simular que ya paso por la revision inicial
    app.Status__c = 'Under Review';
    TriggerHandler.bypass('RentalApplicationTriggerHandler');
    update app;
    TriggerHandler.clearBypass('RentalApplicationTriggerHandler');

    // ACT: rechazar
    Test.startTest();
    app.Status__c = 'Rejected';
    app.RejectionReason__c = 'Below minimum credit score.';
    update app;
    Test.stopTest();

    // ASSERT: la propiedad debe liberarse
    Property__c updatedProp = [
      SELECT Status__c
      FROM Property__c
      WHERE Id = :property.Id
    ];
    Assert.areEqual(
      'Available',
      updatedProp.Status__c,
      'Propiedad debe quedar Available cuando no hay mas aplicaciones abiertas'
    );
  }

  // ----------------------------------------------------------
  // TEST 4: BULK — 200 aplicaciones simultaneas no deben romper limits
  // Este test es el mas importante para validar el disenio bulk-safe
  // ----------------------------------------------------------
  @IsTest
  static void bulkInsert200Applications_shouldNotHitGovernorLimits() {
    // ARRANGE
    Property__c property = TestDataFactory.createProperty('Available', 1500);

    List<Contact> contacts = new List<Contact>();
    for (Integer i = 0; i < 200; i++) {
      contacts.add(
        new Contact(LastName = 'Bulk' + i, Email = 'bulk' + i + '@test.com')
      );
    }
    insert contacts;

    List<RentalApplication__c> apps = new List<RentalApplication__c>();
    for (Contact c : contacts) {
      apps.add(
        new RentalApplication__c(
          Property__c = property.Id,
          Applicant__c = c.Id,
          CreditScore__c = 700,
          MonthlyIncome__c = 5000
        )
      );
    }

    // ACT: insert masivo — si hay SOQL o DML dentro de loops, esto falla
    Test.startTest();
    insert apps;
    Test.stopTest();

    // ASSERT
    Integer count = [
      SELECT COUNT()
      FROM RentalApplication__c
      WHERE Property__c = :property.Id
    ];
    Assert.areEqual(
      200,
      count,
      'Las 200 aplicaciones deben insertarse sin violar governor limits'
    );
  }

  // ----------------------------------------------------------
  // TEST 5: Batch — procesa contratos vencidos correctamente
  // ----------------------------------------------------------
  @IsTest
  static void expiredLeasesBatch_shouldMarkLeasesExpiredAndFreeProperties() {
    // ARRANGE: contrato que vencio ayer
    Property__c property = TestDataFactory.createProperty('Rented', 2000);
    Contact tenant = TestDataFactory.createApplicant('Vargas');
    Lease__c lease = TestDataFactory.createLease(
      property.Id,
      tenant.Id,
      Date.today().addYears(-1),
      Date.today().addDays(-1),
      'Active'
    );

    // ACT
    Test.startTest();
    Database.executeBatch(new ExpiredLeasesBatch(), 200);
    Test.stopTest();

    // ASSERT: el contrato esta vencido y la propiedad libre
    Lease__c updatedLease = [
      SELECT Status__c
      FROM Lease__c
      WHERE Id = :lease.Id
    ];
    Assert.areEqual(
      'Expired',
      updatedLease.Status__c,
      'El Lease debe estar Expired'
    );

    Property__c updatedProp = [
      SELECT Status__c
      FROM Property__c
      WHERE Id = :property.Id
    ];
    Assert.areEqual(
      'Available',
      updatedProp.Status__c,
      'La propiedad debe estar Available despues de que el contrato vence'
    );
  }

  // ----------------------------------------------------------
  // TEST 6: Domain — valores por defecto al insertar
  // ----------------------------------------------------------
  @IsTest
  static void newApplication_shouldHaveDefaultStatusAndSubmittedDate() {
    // ARRANGE: insertar aplicacion SIN especificar Status ni SubmittedDate
    Property__c property = TestDataFactory.createProperty('Available', 1000);
    Contact applicant = TestDataFactory.createApplicant('Nunez');

    RentalApplication__c app = new RentalApplication__c(
      Property__c = property.Id,
      Applicant__c = applicant.Id,
      CreditScore__c = 700,
      MonthlyIncome__c = 4000
      // Status__c y SubmittedDate__c omitidos a proposito
    );

    // ACT
    Test.startTest();
    insert app;
    Test.stopTest();

    // ASSERT: el Domain debe haber puesto los defaults en beforeInsert
    RentalApplication__c inserted = [
      SELECT Status__c, SubmittedDate__c
      FROM RentalApplication__c
      WHERE Id = :app.Id
    ];
    Assert.areEqual(
      'New',
      inserted.Status__c,
      'El status por defecto debe ser New'
    );
    Assert.areEqual(
      Date.today(),
      inserted.SubmittedDate__c,
      'La fecha de envio debe ser hoy por defecto'
    );
  }

  // ----------------------------------------------------------
  // TEST 7: Batch NO procesa contratos vigentes
  // ----------------------------------------------------------
  @IsTest
  static void expiredLeasesBatch_shouldNotProcessActiveLeasesThatAreNotExpired() {
    // ARRANGE: contrato que vence el proximo año (no debe tocarse)
    Property__c property = TestDataFactory.createProperty('Rented', 2000);
    Contact tenant = TestDataFactory.createApplicant('Reyes');
    Lease__c lease = TestDataFactory.createLease(
      property.Id,
      tenant.Id,
      Date.today(),
      Date.today().addYears(1), // vence en un año
      'Active'
    );

    // ACT
    Test.startTest();
    Database.executeBatch(new ExpiredLeasesBatch(), 200);
    Test.stopTest();

    // ASSERT: el contrato vigente no debe ser modificado
    Lease__c untouchedLease = [
      SELECT Status__c
      FROM Lease__c
      WHERE Id = :lease.Id
    ];
    Assert.areEqual(
      'Active',
      untouchedLease.Status__c,
      'Los contratos vigentes NO deben ser modificados por el batch'
    );
  }
}
