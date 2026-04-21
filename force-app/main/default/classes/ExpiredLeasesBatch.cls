// ============================================================
// PATRON ASYNC: BATCH APEX
// ============================================================
// Cuando usar Batch (vs las otras opciones):
//   - Necesitas procesar MUCHOS registros (miles o millones)
//   - Quieres chunking automatico para no violar governor limits
//   - El proceso puede tardar minutos y no quieres timeout
//   - Necesitas Database.Stateful para acumular datos entre chunks
//
// NO usar Batch cuando:
//   - Son pocos registros (< 200) -> Queueable es mas simple
//   - Necesitas resultado inmediato -> sincrono
//   - Solo un trigger lo dispara para registros del momento -> Queueable
//
// Como funciona:
//   start()   -> define QUE registros procesar (QueryLocator soporta hasta 50M filas)
//   execute() -> llamado por cada chunk (tamano definido en executeBatch, default 200)
//   finish()  -> llamado una vez al terminar todos los chunks
// ============================================================
public class ExpiredLeasesBatch implements Database.Batchable<SObject>, Database.Stateful {
  // Database.Stateful: preserva estas variables entre chunks
  // Sin Stateful, cada chunk empieza con variables en cero
  private Integer processedCount = 0;
  private Integer errorCount = 0;

  public Database.QueryLocator start(Database.BatchableContext bc) {
    // QueryLocator puede manejar hasta 50 millones de registros
    // (vs List<SObject> que solo soporta 50,000)
    return Database.getQueryLocator(
      [
        SELECT Id, Status__c, Property__c, EndDate__c, Tenant__c
        FROM Lease__c
        WHERE Status__c = 'Active' AND EndDate__c <= :Date.today()
      ]
    );
  }

  public void execute(Database.BatchableContext bc, List<Lease__c> leases) {
    ApplicationUnitOfWork uow = new ApplicationUnitOfWork();

    for (Lease__c lease : leases) {
      lease.Status__c = 'Expired';
      uow.registerDirty(lease);

      // Liberar la propiedad para nuevas aplicaciones
      uow.registerDirty(
        new Property__c(Id = lease.Property__c, Status__c = 'Available')
      );
    }

    try {
      uow.commitWork();
      processedCount += leases.size();
    } catch (Exception e) {
      errorCount++;
      System.debug(
        LoggingLevel.ERROR,
        'ExpiredLeasesBatch chunk error: ' + e.getMessage()
      );
    }
  }

  public void finish(Database.BatchableContext bc) {
    System.debug(
      'ExpiredLeasesBatch complete — processed: ' +
        processedCount +
        ', errors: ' +
        errorCount
    );
    // En produccion: enviar email de reporte, crear Task de seguimiento,
    // o disparar un Platform Event para notificar a otros sistemas
  }
}
