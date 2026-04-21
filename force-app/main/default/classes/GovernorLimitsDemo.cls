// ============================================================
// PATRON 1: GOVERNOR LIMITS — Disenio proactivo
// ============================================================
// El error mas comun de developers junior/mid: escribir codigo que funciona
// con 1 registro en sandbox, pero explota en produccion con 200.
// Salesforce tiene limites por transaccion (no por registro):
//   - 100 consultas SOQL
//   - 150 sentencias DML
//   - 50,000 filas recuperadas por SOQL
// La regla de oro: NUNCA pongas SOQL o DML dentro de un loop.
// ============================================================
public class GovernorLimitsDemo {
  // -------------------------------------------------------
  // MAL: SOQL dentro del loop — falla con > 100 registros
  // -------------------------------------------------------
  public static void badSoqlPattern(List<RentalApplication__c> applications) {
    for (RentalApplication__c app : applications) {
      // 1 query por registro = 101 registros = LimitException
      Property__c prop = [
        SELECT Id, Status__c, MonthlyRent__c
        FROM Property__c
        WHERE Id = :app.Property__c
      ];
      processApplication(app, prop);
    }
  }

  // -------------------------------------------------------
  // BIEN: recolectar IDs, 1 query, usar Map para lookup
  // -------------------------------------------------------
  public static void goodSoqlPattern(List<RentalApplication__c> applications) {
    // Paso 1: recolectar todos los IDs necesarios
    Set<Id> propertyIds = new Set<Id>();
    for (RentalApplication__c app : applications) {
      propertyIds.add(app.Property__c);
    }

    // Paso 2: UNA sola query para todos los registros
    Map<Id, Property__c> propertiesMap = new Map<Id, Property__c>(
      [
        SELECT Id, Status__c, MonthlyRent__c
        FROM Property__c
        WHERE Id IN :propertyIds
      ]
    );

    // Paso 3: iterar sin tocar la base de datos
    for (RentalApplication__c app : applications) {
      Property__c prop = propertiesMap.get(app.Property__c);
      if (prop != null) {
        processApplication(app, prop);
      }
    }
  }

  // -------------------------------------------------------
  // MAL: DML dentro del loop — falla con > 150 registros
  // -------------------------------------------------------
  public static void badDmlPattern(List<RentalApplication__c> applications) {
    for (RentalApplication__c app : applications) {
      app.Status__c = 'Under Review';
      update app; // 1 DML por registro
    }
  }

  // -------------------------------------------------------
  // BIEN: acumular cambios, 1 sola sentencia DML al final
  // -------------------------------------------------------
  public static void goodDmlPattern(List<RentalApplication__c> applications) {
    for (RentalApplication__c app : applications) {
      app.Status__c = 'Under Review';
    }
    update applications; // 1 DML para todos
  }

  // -------------------------------------------------------
  // CASO REAL: validar ingresos contra renta — bulk safe
  // Simula lo que hace ApplicationDomain.validateIncomeRequirement
  // -------------------------------------------------------
  public static Map<Id, String> validateIncomeRequirement(
    List<RentalApplication__c> applications
  ) {
    Set<Id> propertyIds = new Set<Id>();
    for (RentalApplication__c app : applications) {
      if (app.Property__c != null)
        propertyIds.add(app.Property__c);
    }

    Map<Id, Property__c> propertiesMap = new Map<Id, Property__c>(
      [SELECT Id, MonthlyRent__c FROM Property__c WHERE Id IN :propertyIds]
    );

    Map<Id, String> errors = new Map<Id, String>();
    for (RentalApplication__c app : applications) {
      Property__c prop = propertiesMap.get(app.Property__c);
      if (prop == null || app.MonthlyIncome__c == null)
        continue;

      Decimal requiredIncome = prop.MonthlyRent__c * 3;
      if (app.MonthlyIncome__c < requiredIncome) {
        errors.put(
          app.Id,
          'Income $' +
            app.MonthlyIncome__c +
            ' is below the required $' +
            requiredIncome
        );
      }
    }
    return errors;
  }

  private static void processApplication(
    RentalApplication__c app,
    Property__c prop
  ) {
    // placeholder for business logic
  }
}
