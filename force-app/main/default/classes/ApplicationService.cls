// ============================================================
// PATRON fflib: SERVICE LAYER
// ============================================================
// Responsabilidad: orquestacion del proceso de negocio.
// El Service NO sabe de triggers ni de UI — solo coordina:
//   Selector (leer datos) + Domain (aplicar reglas) + UoW (guardar)
//
// Regla: el Service llama al Selector y al Domain.
//        El Domain NO llama al Service.
//        El Selector NO llama a nadie.
// ============================================================
public class ApplicationService {
  // Evita recursion: cuando nuestros propios updates disparan el trigger de nuevo
  private static Boolean isProcessing = false;

  // -------------------------------------------------------
  // Llamado desde afterInsert: inicia la revision async
  // -------------------------------------------------------
  public static void initiateApplicationReview(
    List<RentalApplication__c> newApps
  ) {
    List<Id> appIds = new List<Id>();
    for (RentalApplication__c app : newApps) {
      appIds.add(app.Id);
    }
    // Usamos Queueable porque: necesita procesar una lista de IDs,
    // en produccion haria un callout HTTP al buro de credito,
    // y Queueable permite encadenamiento si se necesita mas procesamiento
    System.enqueueJob(new CreditCheckQueueable(appIds));
  }

  // -------------------------------------------------------
  // Llamado desde afterUpdate: reacciona a cambios de estado
  // -------------------------------------------------------
  public static void handleStatusChanges(
    List<RentalApplication__c> newList,
    Map<Id, RentalApplication__c> oldMap
  ) {
    if (isProcessing)
      return;

    List<RentalApplication__c> statusChanges = ApplicationDomain.getStatusChanges(
      newList,
      oldMap
    );
    if (statusChanges.isEmpty())
      return;

    isProcessing = true;
    try {
      ApplicationUnitOfWork uow = new ApplicationUnitOfWork();
      ApplicationSelector selector = new ApplicationSelector();

      for (RentalApplication__c app : statusChanges) {
        if (app.Status__c == 'Approved') {
          handleApproval(app, uow, selector);
        } else if (app.Status__c == 'Rejected') {
          handleRejection(app, uow, selector);
        }
      }

      uow.commitWork(); // UN solo bloque de DML para todos los cambios
    } finally {
      isProcessing = false;
    }
  }

  // -------------------------------------------------------
  // Logica de aprobacion:
  //   1. Propiedad -> Rented
  //   2. Crear contrato (Lease) de 1 año
  //   3. Rechazar otras aplicaciones abiertas para la misma propiedad
  // -------------------------------------------------------
  private static void handleApproval(
    RentalApplication__c app,
    ApplicationUnitOfWork uow,
    ApplicationSelector selector
  ) {
    uow.registerDirty(
      new Property__c(Id = app.Property__c, Status__c = 'Rented')
    );

    uow.registerNew(
      new Lease__c(
        Tenant__c = app.Applicant__c,
        Property__c = app.Property__c,
        StartDate__c = Date.today(),
        EndDate__c = Date.today().addYears(1),
        Status__c = 'Active'
      )
    );

    List<RentalApplication__c> others = selector.selectByPropertyId(
      new Set<Id>{ app.Property__c }
    );
    for (RentalApplication__c other : others) {
      if (other.Id == app.Id || other.Status__c == 'Rejected')
        continue;
      other.Status__c = 'Rejected';
      other.RejectionReason__c = 'Another applicant was approved for this property.';
      uow.registerDirty(other);
    }
  }

  // -------------------------------------------------------
  // Logica de rechazo:
  //   Si no quedan otras aplicaciones abiertas, liberar la propiedad
  // -------------------------------------------------------
  private static void handleRejection(
    RentalApplication__c app,
    ApplicationUnitOfWork uow,
    ApplicationSelector selector
  ) {
    List<RentalApplication__c> allApps = selector.selectByPropertyId(
      new Set<Id>{ app.Property__c }
    );

    Boolean hasOpenApplications = false;
    for (RentalApplication__c other : allApps) {
      if (other.Id == app.Id)
        continue;
      if (other.Status__c == 'New' || other.Status__c == 'Under Review') {
        hasOpenApplications = true;
        break;
      }
    }

    if (!hasOpenApplications) {
      uow.registerDirty(
        new Property__c(Id = app.Property__c, Status__c = 'Available')
      );
    }
  }
}
