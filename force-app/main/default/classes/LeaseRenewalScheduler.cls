// ============================================================
// PATRON ASYNC: SCHEDULED APEX
// ============================================================
// Cuando usar Scheduled (vs las otras opciones):
//   - Necesitas ejecutar logica a una hora especifica (diario, semanal, mensual)
//   - Es un proceso de mantenimiento periodico, no disparado por datos
//
// NO usar Scheduled directamente para logica de negocio:
//   - Scheduled solo orquesta: llama a Batch o Queueable
//   - La logica real va en el Batch/Queueable que el Scheduler dispara
//
// Para programar desde Anonymous Apex:
//   LeaseRenewalScheduler.scheduleJob();
//
// Para desprogramar:
//   List<CronTrigger> jobs = [SELECT Id FROM CronTrigger WHERE CronJobDetail.Name = :JOB_NAME];
//   for (CronTrigger j : jobs) System.abortJob(j.Id);
//
// Formato CRON: Segundos Minutos Horas Dia-Mes Mes Dia-Semana [Año]
//   '0 0 6 * * ?'  = todos los dias a las 6:00 AM
//   '0 0 0 1 * ?'  = el primer dia de cada mes a medianoche
//   '0 30 8 ? * MON-FRI' = lunes a viernes a las 8:30 AM
// ============================================================
public class LeaseRenewalScheduler implements Schedulable {
  public static final String CRON_EXPRESSION = '0 0 6 * * ?';
  public static final String JOB_NAME = 'Expired Lease Processor - Daily';

  public static void scheduleJob() {
    System.schedule(JOB_NAME, CRON_EXPRESSION, new LeaseRenewalScheduler());
  }

  public void execute(SchedulableContext sc) {
    // El Scheduler SOLO delega — la logica real esta en el Batch
    Database.executeBatch(new ExpiredLeasesBatch(), 200);
  }
}
