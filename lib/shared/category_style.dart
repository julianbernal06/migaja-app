import 'package:flutter/material.dart';

/// Íconos disponibles para categorías, guardados por clave.
///
/// Se guarda la clave (texto) y no el código del ícono porque Flutter solo
/// incluye en el APK los íconos usados como constantes.
const categoryIcons = <String, IconData>{
  'casa': Icons.home,
  'servicios': Icons.bolt,
  'internet': Icons.wifi,
  'comida': Icons.restaurant,
  'mercado': Icons.shopping_cart,
  'cafe': Icons.local_cafe,
  'transporte': Icons.directions_bus,
  'moto': Icons.two_wheeler,
  'carro': Icons.directions_car,
  'deudas': Icons.request_quote,
  'compras': Icons.shopping_bag,
  'cuidado': Icons.spa,
  'ahorro': Icons.savings,
  'universidad': Icons.school,
  'ocio': Icons.sports_esports,
  'salud': Icons.local_hospital,
  'gimnasio': Icons.fitness_center,
  'mascota': Icons.pets,
  'ropa': Icons.checkroom,
  'regalo': Icons.card_giftcard,
  'celular': Icons.smartphone,
  'suscripcion': Icons.subscriptions,
  'viaje': Icons.flight,
  'otro': Icons.local_offer,
};

IconData iconFor(String key) => categoryIcons[key] ?? Icons.local_offer;

/// Colores que se pueden elegir para una categoría.
const categoryColors = <int>[
  0xFF5C6BC0, 0xFF29B6F6, 0xFF26A69A, 0xFF66BB6A, 0xFFD4E157, 0xFFFFA726,
  0xFFFF7043, 0xFFEC407A, 0xFF7E57C2, 0xFF8D6E63, 0xFF78909C, 0xFF424242,
];
