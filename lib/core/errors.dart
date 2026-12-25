/// Errores propios de la app.
///
/// La interfaz muestra [message] tal cual al usuario, así que debe estar
/// en español y ser entendible. Cualquier otro error (bug, base de datos)
/// se muestra con un mensaje genérico y se registra en el log.
sealed class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Datos inválidos que vienen del usuario (monto en 0, transferencia a la
/// misma cuenta...). Normalmente la interfaz los evita antes de llegar aquí.
class ValidationException extends AppException {
  const ValidationException(super.message);
}
