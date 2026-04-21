// Base class for all trigger handlers. One trigger per object, one handler per trigger.
// This pattern prevents: multiple triggers on same object, logic scattered in triggers,
// and makes it possible to bypass handlers during data migrations or tests.
public abstract class TriggerHandler {
  private static Set<String> bypassedHandlers = new Set<String>();

  public void run() {
    if (bypassedHandlers.contains(getHandlerName()))
      return;

    if (Trigger.isBefore) {
      if (Trigger.isInsert)
        beforeInsert();
      if (Trigger.isUpdate)
        beforeUpdate();
      if (Trigger.isDelete)
        beforeDelete();
    } else {
      if (Trigger.isInsert)
        afterInsert();
      if (Trigger.isUpdate)
        afterUpdate();
      if (Trigger.isDelete)
        afterDelete();
      if (Trigger.isUndelete)
        afterUndelete();
    }
  }

  // Call TriggerHandler.bypass('MyHandlerName') to skip a handler in a specific context
  public static void bypass(String handlerName) {
    bypassedHandlers.add(handlerName);
  }

  public static void clearBypass(String handlerName) {
    bypassedHandlers.remove(handlerName);
  }

  private String getHandlerName() {
    return String.valueOf(this).split(':')[0];
  }

  protected virtual void beforeInsert() {
  }
  protected virtual void beforeUpdate() {
  }
  protected virtual void beforeDelete() {
  }
  protected virtual void afterInsert() {
  }
  protected virtual void afterUpdate() {
  }
  protected virtual void afterDelete() {
  }
  protected virtual void afterUndelete() {
  }
}
