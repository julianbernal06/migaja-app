import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:gastos_hormiga/core/errors.dart';

/// Ejecuta una acción del usuario (guardar, borrar...) y, si falla, avisa
/// en pantalla en vez de fallar en silencio.
///
/// - [AppException]: se muestra su mensaje (ya viene en español).
/// - Cualquier otro error: mensaje genérico + se registra en el log.
///
/// Devuelve el resultado, o null si falló. Para acciones sin resultado usar
/// [guardOk], que distingue "salió bien" de "falló".
Future<T?> guard<T extends Object>(ScaffoldMessengerState messenger, Future<T?> Function() action) async {
  try {
    return await action();
  } on AppException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (e, stack) {
    developer.log('Error inesperado en una acción', name: 'gastos_hormiga', error: e, stackTrace: stack);
    messenger.showSnackBar(const SnackBar(content: Text('Algo salió mal. Intenta de nuevo.')));
  }
  return null;
}

/// Como [guard], para acciones sin resultado: `true` si salió bien.
Future<bool> guardOk(ScaffoldMessengerState messenger, Future<void> Function() action) async {
  final ok = await guard(messenger, () async {
    await action();
    return true;
  });
  return ok ?? false;
}
