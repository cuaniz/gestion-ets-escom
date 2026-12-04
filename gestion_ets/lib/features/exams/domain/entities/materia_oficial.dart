/// Una materia del **calendario oficial** tal como la guarda el scraper en
/// Firestore, con las correcciones del administrador encima.
///
/// El administrador nunca cambia los datos oficiales: sus cambios van en
/// [correcciones] (mismo nombre de campo, valor nuevo) y en [oculto]. Así el
/// siguiente scrapeo no los borra.
class MateriaOficial {
  const MateriaOficial({
    required this.id,
    required this.oficial,
    this.correcciones = const <String, Object?>{},
    this.oculto = false,
  });

  /// Id del documento en Firestore, p. ej.
  /// `2026-2-especial__sistemas-operativos-isc-2020`.
  final String id;

  /// Campos tal como los publicó la página (los escribe el scraper).
  final Map<String, Object?> oficial;

  /// Campos corregidos por el administrador.
  final Map<String, Object?> correcciones;

  /// `true` si el administrador la ocultó de la app.
  final bool oculto;

  /// Valor vigente: el corregido si existe, si no el oficial.
  Object? valor(String campo) =>
      correcciones.containsKey(campo) ? correcciones[campo] : oficial[campo];

  String texto(String campo) => (valor(campo) as String?) ?? '';

  bool estaCorregido(String campo) => correcciones.containsKey(campo);

  bool get tieneCorrecciones => correcciones.isNotEmpty;

  String get materia => texto('materia');
  String get carrera => texto('carrera');
  String get fecha => texto('fecha');
  String get salon => texto('salon');

  /// Horario legible, p. ej. `8:00 a 10:00 y 14:00 a 16:00`.
  String get horario {
    final String desdeFranjas = textoDeFranjas(valor('franjas'));
    return desdeFranjas.isNotEmpty ? desdeFranjas : texto('horarioTexto');
  }
}

/// Campos que el administrador puede corregir.
enum CampoCorregible {
  fecha('fecha', 'Fecha (AAAA-MM-DD)'),
  franjas('franjas', 'Horario'),
  salon('salon', 'Salón / laboratorio'),
  coordinador('coordinador', 'Coordinador'),
  correo('correo', 'Correo del coordinador'),
  nota('nota', 'Nota'),
  proyectoUrl('proyectoUrl', 'Enlace al proyecto'),
  guiaUrl('guiaUrl', 'Enlace a la guía'),
  requiereProyecto('requiereProyecto', 'Requiere proyecto'),
  requiereCorreo('requiereCorreo', 'Pide enviar correo');

  const CampoCorregible(this.clave, this.etiqueta);

  /// Nombre del campo en Firestore.
  final String clave;
  final String etiqueta;
}

/// Compara lo que dejó el administrador en el formulario con los datos
/// oficiales y devuelve solo lo que es distinto. Si un campo vuelve a su
/// valor oficial, deja de ser corrección.
///
/// Reglas extra para que la app muestre bien el cambio:
/// - Si se corrige el horario, también se corrige `horarioTexto`.
/// - Si se corrige el salón, el salón oficial pasa a ser `salonAnterior`
///   (la app muestra "antes …").
Map<String, Object?> calcularCorrecciones(
  Map<String, Object?> oficial,
  Map<String, Object?> editado,
) {
  final Map<String, Object?> correcciones = <String, Object?>{};
  for (final MapEntry<String, Object?> campo in editado.entries) {
    if (!_iguales(campo.value, oficial[campo.key])) {
      correcciones[campo.key] = campo.value;
    }
  }
  if (correcciones.containsKey('franjas')) {
    correcciones['horarioTexto'] = textoDeFranjas(correcciones['franjas']);
  }
  if (correcciones.containsKey('salon')) {
    final String salonOficial = (oficial['salon'] as String?) ?? '';
    correcciones['salonAnterior'] = salonOficial;
  }
  return correcciones;
}

/// Lee un horario escrito por el administrador. Acepta cualquier forma que
/// tenga las horas en orden, p. ej. `8:00 a 10:00 y 14:00 a 16:00`,
/// `8:00-10:00, 14:00-16:00`. Devuelve `null` si no tiene sentido (número
/// impar de horas o una franja que termina antes de empezar).
List<Map<String, Object?>>? franjasDesdeTexto(String texto) {
  final List<int> horas = RegExp(r'(\d{1,2})\s*[:.]\s*(\d{2})')
      .allMatches(texto)
      .map((RegExpMatch m) =>
          int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!))
      .toList();
  if (horas.isEmpty || horas.length.isOdd) {
    return null;
  }
  final List<Map<String, Object?>> franjas = <Map<String, Object?>>[];
  for (int i = 0; i < horas.length; i += 2) {
    if (horas[i] >= horas[i + 1] || horas[i + 1] > 24 * 60) {
      return null;
    }
    franjas.add(<String, Object?>{'inicio': horas[i], 'fin': horas[i + 1]});
  }
  return franjas;
}

/// Texto legible de las franjas (`8:00 a 10:00 y 14:00 a 16:00`). Vacío si
/// no hay franjas válidas.
String textoDeFranjas(Object? franjas) {
  if (franjas is! List) {
    return '';
  }
  String hhmm(Object? minutos) {
    final int m = (minutos as num?)?.toInt() ?? 0;
    return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
  }

  return franjas
      .whereType<Map<Object?, Object?>>()
      .map((Map<Object?, Object?> f) => '${hhmm(f['inicio'])} a ${hhmm(f['fin'])}')
      .join(' y ');
}

bool _iguales(Object? a, Object? b) {
  if (a is List && b is List) {
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (!_iguales(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((Object? k) => b.containsKey(k) && _iguales(a[k], b[k]));
  }
  // Un texto vacío y un campo que no existe significan lo mismo.
  if ((a == null || a == '') && (b == null || b == '')) {
    return true;
  }
  return a == b;
}
