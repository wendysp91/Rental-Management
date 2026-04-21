// ============================================================
// PATRON fflib: DOMAIN LAYER
// ============================================================
// Responsabilidad: reglas de negocio que pertenecen al objeto mismo.
// "Un RentalApplication sabe cuando es valido para si mismo."
//
// Diferencia con Service:
//   - Domain: "esta aplicacion cumple las reglas?" (validacion, defaults, filtros)
//   - Service: "que hacer cuando una aplicacion cambia de estado?" (orquestacion)
// ============================================================
public class ApplicationDomain {
  private List<RentalApplication__c> records;

  public ApplicationDomain(List<RentalApplication__c> records) {
    this.records = records;
  }

  // Regla de negocio: score minimo 600 para aplicar
  public void validateCreditScore() {
    for (RentalApplication__c app : records) {
      if (app.CreditScore__c != null && app.CreditScore__c < 600) {
        app.addError('A minimum credit score of 600 is required to apply.');
      }
    }
  }

  // Regla de negocio: ingresos >= 3x la renta mensual
  // Recibe el mapa de propiedades ya consultado (no hace SOQL — eso es del Selector)
  public void validateIncomeRequirement(Map<Id, Property__c> propertiesMap) {
    for (RentalApplication__c app : records) {
      Property__c prop = propertiesMap.get(app.Property__c);
      if (prop == null || app.MonthlyIncome__c == null)
        continue;

      if (app.MonthlyIncome__c < prop.MonthlyRent__c * 3) {
        app.addError(
          'Monthly income must be at least 3x the monthly rent of $' +
          prop.MonthlyRent__c
        );
      }
    }
  }

  // Valores por defecto al insertar — llamado desde beforeInsert
  public static void setDefaultValues(List<RentalApplication__c> apps) {
    for (RentalApplication__c app : apps) {
      if (String.isBlank(app.Status__c))
        app.Status__c = 'New';
      if (app.SubmittedDate__c == null)
        app.SubmittedDate__c = Date.today();
    }
  }

  // Filtro: retorna solo los registros donde Status__c cambio
  // Util en afterUpdate para no procesar registros sin cambios relevantes
  public static List<RentalApplication__c> getStatusChanges(
    List<RentalApplication__c> newList,
    Map<Id, RentalApplication__c> oldMap
  ) {
    List<RentalApplication__c> changed = new List<RentalApplication__c>();
    for (RentalApplication__c app : newList) {
      if (app.Status__c != oldMap.get(app.Id).Status__c) {
        changed.add(app);
      }
    }
    return changed;
  }

  // Filtro: retorna solo los que tienen un status especifico
  public static List<RentalApplication__c> filterByStatus(
    List<RentalApplication__c> apps,
    String status
  ) {
    List<RentalApplication__c> result = new List<RentalApplication__c>();
    for (RentalApplication__c app : apps) {
      if (app.Status__c == status)
        result.add(app);
    }
    return result;
  }
}
