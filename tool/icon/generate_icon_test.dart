// Genera el ícono de la app ("Migaja": una hormiga cargando una migaja).
//
// Uso:  flutter test tool/icon/generate_icon_test.dart
//       dart run flutter_launcher_icons
//
// Se dibuja con código (y no con una imagen descargada) para poder ajustarlo
// y regenerarlo cuando se quiera.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 1024.0;
const _green = Color(0xFF1F9D6B);
const _greenDark = Color(0xFF0F6B4A);
const _crumb = Color(0xFFFFC857);
const _crumbShade = Color(0xFFE9A23B);

void main() {
  test('genera assets/icon/*.png', () async {
    Directory('assets/icon').createSync(recursive: true);
    // Ícono completo (Android antiguo, iOS): fondo verde + dibujo.
    await _save('assets/icon/icon.png', (c) {
      _background(c);
      _glyph(c, scale: 1.12);
    });
    // Ícono adaptable de Android: solo el dibujo. flutter_launcher_icons le
    // agrega un margen del 16%, así que aquí va más grande.
    await _save('assets/icon/icon_foreground.png', (c) => _glyph(c, scale: 1.15));
  });
}

Future<void> _save(String path, void Function(Canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder, const Rect.fromLTWH(0, 0, _size, _size)));
  final image = await recorder.endRecording().toImage(_size.toInt(), _size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void _background(Canvas c) {
  const rect = Rect.fromLTWH(0, 0, _size, _size);
  c.drawRect(
    rect,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_green, _greenDark],
      ).createShader(rect),
  );
}

/// Hormiga blanca de perfil, mirando a la derecha, con una migaja encima.
void _glyph(Canvas c, {required double scale}) {
  c.save();
  c.translate(_size / 2, _size / 2);
  c.scale(scale);
  c.translate(-_size / 2, -_size / 2);
  // Todo el dibujo se desplaza un poco para quedar centrado visualmente.
  c.translate(-20, -5);

  final white = Paint()..color = Colors.white;
  final legs = Paint()
    ..color = Colors.white
    ..strokeWidth = 30
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  // Patas (tres pares, se dibujan antes que el cuerpo)
  for (final (sx, kx, fx) in const [(490.0, 440.0, 390.0), (520.0, 520.0, 510.0), (550.0, 600.0, 645.0)]) {
    c.drawPath(
      Path()
        ..moveTo(sx, 610)
        ..lineTo(kx, 680)
        ..lineTo(fx, 740),
      legs,
    );
  }

  // Antenas
  final antennae = Paint()
    ..color = Colors.white
    ..strokeWidth = 22
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  c.drawPath(Path()..moveTo(690, 520)..quadraticBezierTo(730, 440, 790, 420), antennae);
  c.drawPath(Path()..moveTo(670, 515)..quadraticBezierTo(690, 430, 735, 395), antennae);

  // Cuerpo: abdomen, tórax y cabeza
  c.drawOval(Rect.fromCenter(center: const Offset(375, 585), width: 230, height: 190), white);
  c.drawOval(Rect.fromCenter(center: const Offset(520, 585), width: 120, height: 105), white);
  c.drawCircle(const Offset(655, 560), 72, white);

  // Ojo
  c.drawCircle(const Offset(680, 545), 14, Paint()..color = _greenDark);

  // Migaja: forma irregular redondeada sobre la espalda
  final crumb = _blob(const Offset(470, 400), 150, seed: 7);
  c.drawPath(crumb.shift(const Offset(0, 10)), Paint()..color = _crumbShade);
  c.drawPath(crumb, Paint()..color = _crumb);
  // Poros de la miga
  final pore = Paint()..color = _crumbShade.withValues(alpha: 0.55);
  for (final (x, y, r) in const [(430.0, 380.0, 16.0), (505.0, 360.0, 12.0), (500.0, 430.0, 14.0), (445.0, 440.0, 10.0)]) {
    c.drawCircle(Offset(x, y), r, pore);
  }
  c.restore();
}

/// Polígono irregular con esquinas suaves (parece un trozo de pan).
Path _blob(Offset center, double radius, {required int seed}) {
  final rnd = math.Random(seed);
  const points = 9;
  final pts = [
    for (var i = 0; i < points; i++)
      () {
        final angle = i * 2 * math.pi / points + rnd.nextDouble() * 0.3;
        final r = radius * (0.78 + rnd.nextDouble() * 0.3);
        return center + Offset(math.cos(angle) * r, math.sin(angle) * r * 0.82);
      }(),
  ];
  final path = Path();
  for (var i = 0; i < points; i++) {
    final p0 = pts[i];
    final p1 = pts[(i + 1) % points];
    final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
    if (i == 0) {
      final prev = pts[points - 1];
      path.moveTo((prev.dx + p0.dx) / 2, (prev.dy + p0.dy) / 2);
    }
    path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
  }
  return path..close();
}
