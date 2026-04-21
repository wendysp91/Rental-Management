// Handles all RentalApplication__c trigger logic by delegating to Domain and Service.
// The trigger itself has zero logic — this handler has all the routing.
public class RentalApplicationTriggerHandler extends TriggerHandler {
  private List<RentalApplication__c> newList;
  private Map<Id, RentalApplication__c> oldMap;

  public RentalApplicationTriggerHandler() {
    this.newList = (List<RentalApplication__c>) Trigger.new;
    this.oldMap = (Map<Id, RentalApplication__c>) Trigger.oldMap;
  }

  // Before insert: set defaults (Status = New, SubmittedDate = today)
  protected override void beforeInsert() {
    ApplicationDomain.setDefaultValues(newList);
  }

  // After insert: kick off async credit check for each new application
  protected override void afterInsert() {
    ApplicationService.initiateApplicationReview(newList);
  }

  // After update: react to status changes (approved -> create lease, rejected -> free property)
  protected override void afterUpdate() {
    ApplicationService.handleStatusChanges(newList, oldMap);
  }
}
