/// **Plan de estudio** (F2.3): el alumno captura los temas de la guía de un
/// ETS y la app los reparte entre los días que faltan. Todo aquí es lógica
/// pura (sin Flutter ni guardado) para poder probarla.
library;

/// Un tema de la guía.
class TemaEstudio {
  const TemaEstudio({
    required this.id,
    required this.titulo,
    this.estudiado = false,
  });

  factory TemaEstudio.fromJson(Map<String, dynamic> json) => TemaEstudio(
        id: json['id']?.toString() ?? '',
        titulo: (json['titulo'] as String? ?? '').trim(),
        estudiado: json['estudiado'] as bool? ?? false,
      );

  final String id;
  final String titulo;
  final bool estudiado;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'titulo': titulo,
        'estudiado': estudiado,
      };

  TemaEstudio copyWith({String? titulo, bool? estudiado}) => TemaEstudio(
        id: id,
        titulo: titulo ?? this.titulo,
        estudiado: estudiado ?? this.estudiado,
      );
}

/// Los temas de un examen y desde cuándo existe el plan (para saber si el
/// alumno va atrasado).
class PlanEstudio {
  const PlanEstudio({
    required this.examenId,
    required this.creadoEn,
    this.temas = const <TemaEstudio>[],
  });

  factory PlanEstudio.fromJson(Map<String, dynamic> json) => PlanEstudio(
        examenId: json['examenId']?.toString() ?? '',
        creadoEn: DateTime.tryParse(json['creadoEn'] as String? ?? '')
                ?.toLocal() ??
            DateTime.now(),
        temas: <TemaEstudio>[
          for (final Object? t
              in (json['temas'] as List<Object?>?) ?? const <Object?>[])
            if (t is Map) TemaEstudio.fromJson(Map<String, dynamic>.from(t)),
        ].where((TemaEstudio t) => t.id.isNotEmpty && t.titulo.isNotEmpty)
            .toList(),
      );

  final String examenId;
  final DateTime creadoEn;
  final List<TemaEstudio> temas;

  List<TemaEstudio> get pendientes =>
      temas.where((TemaEstudio t) => !t.estudiado).toList();

  int get estudiados => temas.where((TemaEstudio t) => t.estudiado).length;

  /// Avance de 0 a 100 (0 si no hay temas).
  int get porcentaje =>
      temas.isEmpty ? 0 : (estudiados * 100 / temas.length).round();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'examenId': examenId,
        'creadoEn': creadoEn.toUtc().toIso8601String(),
        'temas': temas.map((TemaEstudio t) => t.toJson()).toList(),
      };

  PlanEstudio copyWith({List<TemaEstudio>? temas}) => PlanEstudio(
        examenId: examenId,
        creadoEn: creadoEn,
        temas: temas ?? this.temas,
      );

  /// Agrega [titulos] (sin vacíos ni repetidos) al final.
  PlanEstudio conTemasNuevos(List<String> titulos, {required DateTime ahora}) {
    final Set<String> existentes = <String>{
      for (final TemaEstudio t in temas) t.titulo.toLowerCase(),
    };
    final List<TemaEstudio> nuevos = <TemaEstudio>[];
    int n = 0;
    for (final String crudo in titulos) {
      final String titulo = limpiarTema(crudo);
      if (titulo.isEmpty || !existentes.add(titulo.toLowerCase())) {
        continue;
      }
      nuevos.add(TemaEstudio(
        id: '${ahora.microsecondsSinceEpoch}-${n++}',
        titulo: titulo,
      ));
    }
    return copyWith(temas: <TemaEstudio>[...temas, ...nuevos]);
  }
}

/// Quita viñetas y numeración al pegar la lista de temas de un PDF
/// (`1.`, `1.2)`, `-`, `•`, `*`).
String limpiarTema(String linea) => linea
    .trim()
    // Viñetas; `1.` o `1.2)`; o `1.2 ` (no quita el 2 de "2D").
    .replaceFirst(
      RegExp(r'^([-•*·]+\s*|\d+(\.\d+)+\s+|\d+(\.\d+)*[.)]\s*)'),
      '',
    )
    .trim();

DateTime _dia(DateTime f) => DateTime(f.year, f.month, f.day);

/// Días para estudiar: de hoy al día anterior al examen. Si el examen es hoy
/// o mañana, solo hoy. Si ya pasó, ninguno.
List<DateTime> diasDeEstudio(DateTime ahora, DateTime fechaExamen) {
  if (!fechaExamen.isAfter(ahora)) {
    return const <DateTime>[];
  }
  final DateTime hoy = _dia(ahora);
  final DateTime ultimo =
      _dia(fechaExamen).subtract(const Duration(days: 1));
  if (ultimo.isBefore(hoy)) {
    return <DateTime>[hoy];
  }
  return <DateTime>[
    for (DateTime d = hoy; !d.isAfter(ultimo); d = DateTime(d.year, d.month, d.day + 1))
      d,
  ];
}

/// Reparte los temas **pendientes** entre los días que quedan, en orden y
/// lo más parejo posible (los primeros días llevan uno más si no alcanza
/// exacto). Como siempre parte de lo pendiente y de hoy, si el alumno se
/// atrasa los temas se **reacomodan solos** en los días restantes.
Map<DateTime, List<TemaEstudio>> repartirTemas(
  PlanEstudio plan,
  DateTime ahora,
  DateTime fechaExamen,
) {
  final List<DateTime> dias = diasDeEstudio(ahora, fechaExamen);
  final List<TemaEstudio> pendientes = plan.pendientes;
  final Map<DateTime, List<TemaEstudio>> reparto =
      <DateTime, List<TemaEstudio>>{};
  if (dias.isEmpty || pendientes.isEmpty) {
    return reparto;
  }
  final int base = pendientes.length ~/ dias.length;
  final int extra = pendientes.length % dias.length;
  int i = 0;
  for (int d = 0; d < dias.length && i < pendientes.length; d++) {
    final int cuantos = base + (d < extra ? 1 : 0);
    if (cuantos == 0) {
      continue;
    }
    reparto[dias[d]] = pendientes.sublist(i, i + cuantos);
    i += cuantos;
  }
  return reparto;
}

/// Cuántos temas debería llevar estudiados al empezar el día de hoy si
/// hubiera seguido el plan desde que lo creó.
int temasEsperados(PlanEstudio plan, DateTime ahora, DateTime fechaExamen) {
  final DateTime inicio = _dia(plan.creadoEn);
  final DateTime examen = _dia(fechaExamen);
  final int totalDias = examen.difference(inicio).inDays;
  if (totalDias <= 0) {
    return 0;
  }
  final int transcurridos =
      _dia(ahora).difference(inicio).inDays.clamp(0, totalDias);
  return (plan.temas.length * transcurridos / totalDias).floor();
}

/// `true` si lleva menos temas de los que debería.
bool vaAtrasado(PlanEstudio plan, DateTime ahora, DateTime fechaExamen) =>
    fechaExamen.isAfter(ahora) &&
    plan.estudiados < temasEsperados(plan, ahora, fechaExamen);
