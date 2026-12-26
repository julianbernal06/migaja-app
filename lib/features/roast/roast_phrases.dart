/// Frases de los comentarios graciosos.
///
/// Marcadores disponibles: {titulo} {monto} {categoria} {n} {hora}
/// {proyeccion} {pct} {dia} {dias} {faltan} {saldo}.
///
/// Regla de oro: el chiste es sobre el gasto, nunca sobre el cuerpo,
/// la familia o la situación económica de la persona.
library;

enum RoastLevel { suave, sarcastico, sinPiedad }

/// Qué situación disparó el comentario (en orden de prioridad en el motor).
enum RoastTrigger { budgetExceeded, budget80, nearPayday, manyToday, lateNightDelivery, lateNight, online, eatingOut, projection, hormiga, goodStreak }

class Phrase {
  const Phrase(this.id, this.trigger, this.level, this.text);
  final String id;
  final RoastTrigger trigger;
  final RoastLevel level;
  final String text;
}

const _s = RoastLevel.suave;
const _m = RoastLevel.sarcastico;
const _x = RoastLevel.sinPiedad;

const roastPhrases = <Phrase>[
  // --- Gasto hormiga en general
  Phrase('h1', RoastTrigger.hormiga, _s, 'Un {titulo} de {monto}. Pequeñito, pero las hormigas también comen poquito y mira cómo crecen 🐜'),
  Phrase('h2', RoastTrigger.hormiga, _s, 'Registrado: {titulo}. Ojo que de {monto} en {monto} se va el sueldo 👀'),
  Phrase('h3', RoastTrigger.hormiga, _m, '¿{titulo} por {monto}? En la casa había sopa y lo sabes 🍲'),
  Phrase('h4', RoastTrigger.hormiga, _m, "Otros {monto} pa'l mecato. Las hormigas ya te van a dar las llaves del hormiguero 🐜🔑"),
  Phrase('h5', RoastTrigger.hormiga, _m, '{titulo}: delicioso hoy, doloroso a fin de mes 😋➡️😭'),
  Phrase('h6', RoastTrigger.hormiga, _x, 'El responsable de que no tengas plata ya lo encontré: mírate al espejo 🪞'),
  Phrase('h7', RoastTrigger.hormiga, _x, 'Sigue así y en diciembre te echan a la olla con la lechona 🐷'),
  Phrase('h8', RoastTrigger.hormiga, _x, '{monto} en {titulo}. Tu billetera pidió traslado a alguien más juicioso 👛✈️'),

  // --- Comida fuera / domicilios
  Phrase('c1', RoastTrigger.eatingOut, _s, '{titulo} fuera de casa. Rico, pero la nevera también tiene sentimientos 🧊'),
  Phrase('c2', RoastTrigger.eatingOut, _m, 'Pediste {titulo} y en la nevera había arroz de ayer. El arroz está llorando 😢🍚'),
  Phrase('c3', RoastTrigger.eatingOut, _m, 'Comiste {titulo} pero en la casa tenías sopa. La sopa no te lo va a perdonar 🍲'),
  Phrase('c4', RoastTrigger.eatingOut, _x, '{monto} en {titulo}. Con eso hacías mercado para tres días, pero bueno, tú sabrás 🛒'),

  // --- De noche
  Phrase('n1', RoastTrigger.lateNight, _s, '¿{titulo} a las {hora}? El cuerpo pide cama, no gastos 🛌'),
  Phrase('n2', RoastTrigger.lateNight, _m, '{titulo} a las {hora}. A esta hora hasta la nevera está durmiendo 🌙'),
  Phrase('n3', RoastTrigger.lateNight, _x, 'Son las {hora} y gastando {monto}. A esta hora solo deciden mal los búhos y tú 🦉'),

  // --- Domicilios de noche
  Phrase('r1', RoastTrigger.lateNightDelivery, _s, '¿Domicilio a las {hora}? El cuerpo pide cama, no domicilio 🛌'),
  Phrase('r2', RoastTrigger.lateNightDelivery, _m, 'Domicilio a las {hora}… el domiciliario ya te saluda por el nombre 🛵'),
  Phrase('r3', RoastTrigger.lateNightDelivery, _x, '{monto} en domicilio a las {hora}. El repartidor ya te tiene en favoritos 🛵💸'),

  // --- Compras online
  Phrase('o1', RoastTrigger.online, _s, 'Compra online registrada. ¿Lo necesitabas o solo estaba en descuento? 🤔'),
  Phrase('o2', RoastTrigger.online, _m, 'Otro paquete en camino. El de la transportadora ya es como de la familia 📦'),
  Phrase('o3', RoastTrigger.online, _m, '{titulo} por {monto}. El algoritmo te conoce mejor que tu mamá 📱'),
  Phrase('o4', RoastTrigger.online, _x, 'Felicitaciones: acabas de financiar las vacaciones del dueño de la tienda 🏝️'),

  // --- Muchos antojos en el día
  Phrase('d1', RoastTrigger.manyToday, _s, 'Van {n} antojos hoy. ¿Hacemos una pausa? 🙏'),
  Phrase('d2', RoastTrigger.manyToday, _m, 'Van {n} antojos hoy. Las hormigas ya te pusieron foto en la pared 🐜🖼️'),
  Phrase('d3', RoastTrigger.manyToday, _x, '{n} antojos en un día. A este paso en diciembre te echan a la olla 🐷🔥'),

  // --- Presupuesto al 80%
  Phrase('p1', RoastTrigger.budget80, _s, 'Llevas el {pct}% de {categoria} y vamos en el día {dia}. Con calma 🧘'),
  Phrase('p2', RoastTrigger.budget80, _m, '{pct}% de {categoria} gastado el día {dia}. Respira. Suelta el celular 🧘📵'),
  Phrase('p3', RoastTrigger.budget80, _x, '{pct}% de {categoria} y apenas es día {dia}. El resto del mes va a ser a punta de agua de panela ☕'),

  // --- Presupuesto superado
  Phrase('e1', RoastTrigger.budgetExceeded, _s, 'Te pasaste del presupuesto de {categoria}. No pasa nada, mañana es otro día 💪'),
  Phrase('e2', RoastTrigger.budgetExceeded, _m, 'Te pasaste en {categoria}. Oficialmente estás gastando plata de tu yo del futuro 🔮'),
  Phrase('e3', RoastTrigger.budgetExceeded, _x, 'Presupuesto de {categoria}: reventado 💥. Tu yo del futuro ya está buscando abogado ⚖️'),

  // --- Cerca del día de pago y con poca plata
  Phrase('q1', RoastTrigger.nearPayday, _s, 'Faltan {faltan} días para el pago y te quedan {saldo}. Con cariño: frena un poquito 🙏'),
  Phrase('q2', RoastTrigger.nearPayday, _m, 'Faltan {faltan} días para la nómina y te quedan {saldo}. Modo supervivencia: activado 🥫'),
  Phrase('q3', RoastTrigger.nearPayday, _x, '{faltan} días para el pago, {saldo} en la cuenta y tú comprando {titulo}. Valiente 🫡'),

  // --- Proyección anual de antojos
  Phrase('y1', RoastTrigger.projection, _s, 'A este ritmo, tus antojos al año serían {proyeccion}. Solo para que lo sepas 📊'),
  Phrase('y2', RoastTrigger.projection, _m, 'A este ritmo te gastas {proyeccion} al año en antojos. Eso ya es un viaje 🏖️'),
  Phrase('y3', RoastTrigger.projection, _x, '{proyeccion} al año en hormiga. Con eso te comprabas otro tú, pero más ahorrador 🤖'),

  // --- Rachas buenas (también hay que celebrar)
  Phrase('g1', RoastTrigger.goodStreak, _s, '{dias} días sin antojos. ¡Bien ahí! 🎉'),
  Phrase('g2', RoastTrigger.goodStreak, _m, '{dias} días sin hormiga. ¿Estás bien? Parpadea dos veces si te secuestraron 👀'),
  Phrase('g3', RoastTrigger.goodStreak, _x, '{dias} días sin antojos. Las hormigas están empacando maletas 🐜🧳'),
];
