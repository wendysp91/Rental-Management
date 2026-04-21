// La regla del trigger: CERO logica aqui. Una linea, una clase.
trigger RentalApplicationTrigger on RentalApplication__c(
  before insert,
  before update,
  after insert,
  after update
) {
  new RentalApplicationTriggerHandler().run();
}
