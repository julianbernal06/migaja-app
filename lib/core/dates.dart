const meses = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

/// "Diciembre"
String monthName(DateTime d) => meses[d.month - 1];

/// "25 dic 2026"
String formatDate(DateTime d) => '${d.day} ${monthName(d).substring(0, 3).toLowerCase()} ${d.year}';
