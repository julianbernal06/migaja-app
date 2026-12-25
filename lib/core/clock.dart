/// Fuente de la hora actual.
///
/// La app nunca llama `DateTime.now()` directamente en la lógica: lo pide al
/// `clockProvider`. Así los tests pueden fijar "hoy" (ej. probar el cierre de
/// mes o el día de pago) sin depender de la fecha real.
typedef Clock = DateTime Function();

DateTime systemClock() => DateTime.now();
