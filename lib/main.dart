import 'dart:developer' as developer;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastos_hormiga/app/app.dart';

void main() {
  // Ningún error queda sin registrar: los de Flutter (al dibujar) y los de
  // código asíncrono que nadie atrapó. Aquí se conectaría un servicio de
  // reporte de errores (ej. Sentry o Crashlytics) si la app crece.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    developer.log('Error de Flutter', name: 'gastos_hormiga', error: details.exception, stackTrace: details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    developer.log('Error no atrapado', name: 'gastos_hormiga', error: error, stackTrace: stack);
    return true;
  };

  runApp(const ProviderScope(child: GastosHormigaApp()));
}
