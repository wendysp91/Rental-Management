// ============================================================
// PATRON ASYNC: QUEUEABLE
// ============================================================
// Cuando usar Queueable (vs las otras opciones):
//   - Necesitas procesar datos mas complejos que @future (puedes pasar objetos)
//   - Necesitas hacer un callout HTTP (implementa Database.AllowCallouts)
//   - Necesitas encadenar jobs (System.enqueueJob dentro del execute)
//   - Necesitas Id del job para monitoreo (QueueableContext te lo da)
//
// NO usar Queueable cuando:
//   - Solo necesitas un simple callout sin datos complejos -> @future
//   - Necesitas procesar millones de registros -> Batch
//   - Necesitas ejecutarse a una hora especifica -> Scheduled
// ============================================================
public class CreditCheckQueueable implements Queueable {
  private List<Id> applicationIds;

  public CreditCheckQueueable(List<Id> applicationIds) {
    this.applicationIds = applicationIds;
  }

  public void execute(QueueableContext context) {
    ApplicationSelector selector = new ApplicationSelector();
    Map<Id, RentalApplication__c> apps = selector.selectByIds(
      new Set<Id>(applicationIds)
    );

    ApplicationUnitOfWork uow = new ApplicationUnitOfWork();

    for (RentalApplication__c app : apps.values()) {
      // En produccion real: HTTP callout al buro de credito aqui
      // Se implementaria con: HttpRequest req = new HttpRequest(); ...
      // La interfaz seria: implements Queueable, Database.AllowCallouts

      app.Status__c = evaluateApplication(app);
      if (app.Status__c == 'Rejected') {
        app.RejectionReason__c = buildRejectionReason(app);
      }
      uow.registerDirty(app);
    }

    uow.commitWork();
    // Este update dispara afterUpdate en el trigger, que llama
    // ApplicationService.handleStatusChanges — ahi se crean Leases, etc.
  }

  private String evaluateApplication(RentalApplication__c app) {
    Decimal rent = app.Property__r.MonthlyRent__c != null
      ? app.Property__r.MonthlyRent__c
      : 0;
    Decimal income = app.MonthlyIncome__c != null ? app.MonthlyIncome__c : 0;
    Decimal credit = app.CreditScore__c != null ? app.CreditScore__c : 0;

    if (credit < 600)
      return 'Rejected';
    if (income < rent * 3)
      return 'Rejected';

    return 'Under Review'; // paso la revision automatica, va a revision humana
  }

  private String buildRejectionReason(RentalApplication__c app) {
    Decimal rent = app.Property__r.MonthlyRent__c != null
      ? app.Property__r.MonthlyRent__c
      : 0;

    if (app.CreditScore__c == null || app.CreditScore__c < 600) {
      return 'Credit score of ' +
        (Integer) app.CreditScore__c +
        ' is below the minimum of 600.';
    }
    return 'Monthly income of $' +
      app.MonthlyIncome__c +
      ' does not meet the 3x rent requirement of $' +
      (rent * 3) +
      '.';
  }
}
