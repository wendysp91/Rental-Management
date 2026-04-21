// ============================================================
// PATRON fflib: UNIT OF WORK
// ============================================================
// Problema que resuelve: sin este patron, el DML queda disperso
// en Service, Domain, y hasta en triggers. Resultado: multiples
// DML statements, orden impredecible, y rollbacks parciales.
//
// Con Unit of Work:
//   1. Registras los cambios durante el proceso (registerNew/Dirty/Deleted)
//   2. Al final, commitWork() ejecuta TODO en orden correcto con 1 DML cada uno
//   3. Si algo falla, el savepoint automatico de Apex hace rollback de todo
//
// Nota: fflib tiene una implementacion mucho mas robusta que maneja
// relaciones entre objetos y orden de insercion automaticamente.
// Esta es la version educativa para entender el concepto.
// ============================================================
public class ApplicationUnitOfWork {
  private List<SObject> recordsToInsert = new List<SObject>();
  private List<SObject> recordsToUpdate = new List<SObject>();
  private List<SObject> recordsToDelete = new List<SObject>();

  public void registerNew(SObject record) {
    recordsToInsert.add(record);
  }

  public void registerDirty(SObject record) {
    recordsToUpdate.add(record);
  }

  public void registerDeleted(SObject record) {
    recordsToDelete.add(record);
  }

  // Ejecuta todos los DML pendientes. Llamar UNA vez al final del proceso.
  public void commitWork() {
    if (!recordsToInsert.isEmpty())
      insert recordsToInsert;
    if (!recordsToUpdate.isEmpty())
      update recordsToUpdate;
    if (!recordsToDelete.isEmpty())
      delete recordsToDelete;
  }
}
