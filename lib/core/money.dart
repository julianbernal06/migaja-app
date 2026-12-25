import 'package:flutter/services.dart';

/// Utilidades para manejar pesos colombianos (COP).
///
/// Los montos se guardan siempre como `int` (pesos enteros, sin decimales)
/// para evitar errores de redondeo de `double`.

/// Convierte lo que escribe el usuario a pesos enteros.
///
/// Acepta el formato colombiano: "15.000", "$15.000", "15000", "15 000".
/// Como el COP no usa centavos en la práctica, se ignora todo lo que no
/// sea dígito. Devuelve `null` si no hay ningún dígito.
int? parseCop(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  return int.tryParse(digits);
}

/// Formatea pesos con punto de miles: 15000 -> "$15.000", -2500 -> "-$2.500".
String formatCop(int amount) => '${amount < 0 ? '-' : ''}\$${formatCopDigits(amount.abs())}';

/// Solo los dígitos con punto de miles, sin "$": 15000 -> "15.000".
/// Es lo que va dentro de un campo de texto de monto.
String formatCopDigits(int amount) {
  final digits = amount.abs().toString();
  final buffer = StringBuffer(amount < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Formatea el campo de texto mientras se escribe: "15000" -> "15.000".
class CopInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final value = parseCop(newValue.text);
    if (value == null) return const TextEditingValue();
    final text = formatCopDigits(value); // sin el "$"
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
