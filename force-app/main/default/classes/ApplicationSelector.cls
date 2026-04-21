// ============================================================
// PATRON fflib: SELECTOR LAYER
// ============================================================
// Responsabilidad UNICA: todas las queries de RentalApplication__c
// viven aqui. Ningun otro lugar del codigo escribe SOQL sobre este objeto.
//
// Ventajas:
//   - Un solo lugar para cambiar campos en queries
//   - Facil de mockear en tests
//   - Evita queries duplicadas con campos olvidados
// ============================================================
public class ApplicationSelector {
  // Recupera aplicaciones por propiedad — usado al aprobar/rechazar para
  // encontrar otras aplicaciones abiertas sobre la misma propiedad
  public List<RentalApplication__c> selectByPropertyId(Set<Id> propertyIds) {
    return [
      SELECT
        Id,
        Status__c,
        Applicant__c,
        Property__c,
        CreditScore__c,
        MonthlyIncome__c,
        RejectionReason__c
      FROM RentalApplication__c
      WHERE Property__c IN :propertyIds
    ];
  }

  // Recupera por IDs con datos del padre Property — usado en CreditCheckQueueable
  // donde necesitamos la renta para validar el ingreso del solicitante
  public Map<Id, RentalApplication__c> selectByIds(Set<Id> ids) {
    return new Map<Id, RentalApplication__c>(
      [
        SELECT
          Id,
          Status__c,
          Applicant__c,
          Property__c,
          CreditScore__c,
          MonthlyIncome__c,
          RejectionReason__c,
          Property__r.MonthlyRent__c,
          Property__r.Status__c
        FROM RentalApplication__c
        WHERE Id IN :ids
      ]
    );
  }

  // Recupera aplicaciones pendientes de revision — util para reportes o procesos manuales
  public List<RentalApplication__c> selectPending() {
    return [
      SELECT
        Id,
        Status__c,
        Applicant__c,
        Property__c,
        CreditScore__c,
        MonthlyIncome__c,
        SubmittedDate__c
      FROM RentalApplication__c
      WHERE Status__c IN ('New', 'Under Review')
      ORDER BY SubmittedDate__c ASC
    ];
  }
}
