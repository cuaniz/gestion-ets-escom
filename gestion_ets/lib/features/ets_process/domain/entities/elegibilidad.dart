/// **Verificador de elegibilidad** (F2.4): un asistente de preguntas de sí o
/// no que dice si el alumno puede presentar un ETS y qué documentos necesita.
///
/// Las preguntas y las reglas viven en Firestore (dentro de `contenido/guia`,
/// campo `elegibilidad`) para que el administrador las cambie sin publicar
/// otra versión de la app. Si no hay nada publicado se usan las de
/// [ReglasElegibilidad.porDefecto].
library;

/// Una pregunta de sí o no del asistente.
class PreguntaElegibilidad {
  const PreguntaElegibilidad({
    required this.id,
    required this.texto,
    this.ayuda = '',
  });

  factory PreguntaElegibilidad.fromJson(Map<String, dynamic> json) =>
      PreguntaElegibilidad(
        id: json['id']?.toString().trim() ?? '',
        texto: (json['texto'] as String? ?? '').trim(),
        ayuda: (json['ayuda'] as String? ?? '').trim(),
      );

  final String id;
  final String texto;

  /// Explicación corta debajo de la pregunta (opcional).
  final String ayuda;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'texto': texto,
        'ayuda': ayuda,
      };

  @override
  bool operator ==(Object other) =>
      other is PreguntaElegibilidad &&
      other.id == id &&
      other.texto == texto &&
      other.ayuda == ayuda;

  @override
  int get hashCode => Object.hash(id, texto, ayuda);
}

/// Una regla: **cuando** las respuestas coinciden con [cuando], el resultado
/// es esta regla. Las reglas se revisan en orden y gana la primera.
class ReglaElegibilidad {
  const ReglaElegibilidad({
    required this.cuando,
    required this.elegible,
    required this.titulo,
    this.detalle = '',
    this.recomendacion = '',
    this.documentos = const <String>[],
  });

  factory ReglaElegibilidad.fromJson(Map<String, dynamic> json) {
    final Object? cuando = json['cuando'];
    return ReglaElegibilidad(
      cuando: <String, bool>{
        if (cuando is Map)
          for (final MapEntry<Object?, Object?> e in cuando.entries)
            if (e.value is bool) e.key.toString(): e.value! as bool,
      },
      elegible: json['elegible'] as bool? ?? false,
      titulo: (json['titulo'] as String? ?? '').trim(),
      detalle: (json['detalle'] as String? ?? '').trim(),
      recomendacion: (json['recomendacion'] as String? ?? '').trim(),
      documentos: <String>[
        for (final Object? d
            in (json['documentos'] as List<Object?>?) ?? const <Object?>[])
          if (d != null && d.toString().isNotEmpty) d.toString(),
      ],
    );
  }

  /// Respuesta esperada por cada pregunta (id → sí/no). Las preguntas que
  /// no aparecen dan igual.
  final Map<String, bool> cuando;
  final bool elegible;
  final String titulo;
  final String detalle;
  final String recomendacion;

  /// Ids de los documentos de la guía que necesita (`GuiaTramite.documentos`).
  final List<String> documentos;

  /// `true` si todas sus condiciones ya se respondieron y coinciden.
  bool seCumple(Map<String, bool> respuestas) => cuando.entries.every(
        (MapEntry<String, bool> c) => respuestas[c.key] == c.value,
      );

  /// `true` si ninguna respuesta dada contradice sus condiciones (todavía
  /// puede llegar a cumplirse).
  bool esCompatible(Map<String, bool> respuestas) => cuando.entries.every(
        (MapEntry<String, bool> c) =>
            !respuestas.containsKey(c.key) || respuestas[c.key] == c.value,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'cuando': cuando,
        'elegible': elegible,
        'titulo': titulo,
        'detalle': detalle,
        'recomendacion': recomendacion,
        'documentos': documentos,
      };

  ReglaElegibilidad copyWith({
    Map<String, bool>? cuando,
    bool? elegible,
    String? titulo,
    String? detalle,
    String? recomendacion,
    List<String>? documentos,
  }) =>
      ReglaElegibilidad(
        cuando: cuando ?? this.cuando,
        elegible: elegible ?? this.elegible,
        titulo: titulo ?? this.titulo,
        detalle: detalle ?? this.detalle,
        recomendacion: recomendacion ?? this.recomendacion,
        documentos: documentos ?? this.documentos,
      );
}

/// Preguntas y reglas del verificador, con la lógica para recorrerlas.
class ReglasElegibilidad {
  const ReglasElegibilidad({required this.preguntas, required this.reglas});

  factory ReglasElegibilidad.porDefecto() => const ReglasElegibilidad(
        preguntas: _preguntasPorDefecto,
        reglas: _reglasPorDefecto,
      );

  /// Si falta algo, viene vacío o no es válido, se usan las de por defecto
  /// (nunca se queda el alumno sin verificador).
  factory ReglasElegibilidad.fromJson(Object? json) {
    if (json is! Map) {
      return ReglasElegibilidad.porDefecto();
    }
    final ReglasElegibilidad leidas = ReglasElegibilidad(
      preguntas: <PreguntaElegibilidad>[
        for (final Object? p
            in (json['preguntas'] as List<Object?>?) ?? const <Object?>[])
          if (p is Map)
            PreguntaElegibilidad.fromJson(Map<String, dynamic>.from(p)),
      ],
      reglas: <ReglaElegibilidad>[
        for (final Object? r
            in (json['reglas'] as List<Object?>?) ?? const <Object?>[])
          if (r is Map) ReglaElegibilidad.fromJson(Map<String, dynamic>.from(r)),
      ],
    );
    return leidas.validar() == null ? leidas : ReglasElegibilidad.porDefecto();
  }

  final List<PreguntaElegibilidad> preguntas;
  final List<ReglaElegibilidad> reglas;

  /// Resultado cuando ninguna regla coincide con las respuestas.
  static const ReglaElegibilidad sinRegla = ReglaElegibilidad(
    cuando: <String, bool>{},
    elegible: false,
    titulo: 'Consulta tu caso en Gestión Escolar',
    detalle: 'Tus respuestas no coinciden con ningún caso conocido.',
    recomendacion:
        'Acude o escribe a Gestión Escolar de ESCOM antes de pagar tu ETS.',
  );

  /// `null` si son válidas; si no, el motivo en español.
  String? validar() {
    if (preguntas.isEmpty) {
      return 'Debe haber al menos una pregunta';
    }
    if (reglas.isEmpty) {
      return 'Debe haber al menos una regla';
    }
    final Set<String> ids = <String>{};
    for (final PreguntaElegibilidad p in preguntas) {
      if (p.id.isEmpty || p.texto.isEmpty) {
        return 'Todas las preguntas necesitan texto';
      }
      if (!ids.add(p.id)) {
        return 'Hay dos preguntas con el mismo id (${p.id})';
      }
    }
    for (int i = 0; i < reglas.length; i++) {
      final ReglaElegibilidad r = reglas[i];
      if (r.titulo.isEmpty) {
        return 'La regla ${i + 1} necesita un título';
      }
      if (r.cuando.isEmpty) {
        return 'La regla ${i + 1} necesita al menos una condición';
      }
      if (!r.cuando.keys.every(ids.contains)) {
        return 'La regla ${i + 1} usa una pregunta que ya no existe';
      }
    }
    return null;
  }

  /// La primera regla que se cumple con las [respuestas], o `null` si
  /// todavía faltan preguntas por contestar.
  ReglaElegibilidad? resultado(Map<String, bool> respuestas) {
    for (final ReglaElegibilidad r in reglas) {
      if (r.seCumple(respuestas)) {
        return r;
      }
    }
    return siguientePregunta(respuestas) == null ? sinRegla : null;
  }

  /// La siguiente pregunta que importa: la primera sin contestar que usa
  /// alguna regla que todavía puede cumplirse. Así no se hacen preguntas
  /// que ya no cambian el resultado (funciona como un árbol de decisión).
  PreguntaElegibilidad? siguientePregunta(Map<String, bool> respuestas) {
    if (reglas.any((ReglaElegibilidad r) => r.seCumple(respuestas))) {
      return null;
    }
    final Iterable<ReglaElegibilidad> posibles =
        reglas.where((ReglaElegibilidad r) => r.esCompatible(respuestas));
    for (final PreguntaElegibilidad p in preguntas) {
      if (!respuestas.containsKey(p.id) &&
          posibles.any((ReglaElegibilidad r) => r.cuando.containsKey(p.id))) {
        return p;
      }
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'preguntas':
            preguntas.map((PreguntaElegibilidad p) => p.toJson()).toList(),
        'reglas': reglas.map((ReglaElegibilidad r) => r.toJson()).toList(),
      };

  ReglasElegibilidad copyWith({
    List<PreguntaElegibilidad>? preguntas,
    List<ReglaElegibilidad>? reglas,
  }) =>
      ReglasElegibilidad(
        preguntas: preguntas ?? this.preguntas,
        reglas: reglas ?? this.reglas,
      );
}

const List<PreguntaElegibilidad> _preguntasPorDefecto = <PreguntaElegibilidad>[
  PreguntaElegibilidad(
    id: 'reprobo',
    texto: '¿Cursaste la materia y no la acreditaste?',
    ayuda: 'Aparece reprobada o con NP (no presentó) en tu historial del SAES.',
  ),
  PreguntaElegibilidad(
    id: 'inscrito',
    texto: '¿Estás inscrito en el periodo escolar actual?',
    ayuda: 'Tu estatus en el SAES aparece como inscrito este semestre.',
  ),
  PreguntaElegibilidad(
    id: 'dictamen',
    texto: '¿Tienes un dictamen vigente de la COSIE o del CGC?',
    ayuda: 'Solo si tu situación escolar lo requiere.',
  ),
];

const List<ReglaElegibilidad> _reglasPorDefecto = <ReglaElegibilidad>[
  ReglaElegibilidad(
    cuando: <String, bool>{'reprobo': false},
    elegible: false,
    titulo: 'No procede presentar ETS',
    detalle: 'Según el Reglamento General de Estudios del IPN, solo puedes '
        'presentar a título de suficiencia una materia que ya cursaste y no '
        'acreditaste.',
    recomendacion: 'Inscribe la materia de forma ordinaria en tu '
        'reinscripción o revisa tu trayectoria en Gestión Escolar.',
  ),
  ReglaElegibilidad(
    cuando: <String, bool>{'reprobo': true, 'inscrito': true},
    elegible: true,
    titulo: 'Puedes presentar el ETS',
    detalle: 'Cursaste la materia sin acreditarla y estás inscrito en el '
        'periodo actual.',
    recomendacion: 'Agrégala a Mis ETS y sigue los pasos del trámite en las '
        'fechas de la convocatoria.',
    documentos: <String>['ficha_pago', 'comprobante_saes', 'credencial'],
  ),
  ReglaElegibilidad(
    cuando: <String, bool>{'reprobo': true, 'inscrito': false, 'dictamen': true},
    elegible: true,
    titulo: 'Puedes presentar el ETS con tu dictamen',
    detalle: 'Aunque no estás inscrito, tu dictamen vigente te permite '
        'presentar.',
    recomendacion: 'Lleva tu dictamen a la ventanilla de Gestión Escolar al '
        'inscribirte.',
    documentos: <String>[
      'ficha_pago',
      'dictamen',
      'comprobante_saes',
      'credencial',
    ],
  ),
  ReglaElegibilidad(
    cuando: <String, bool>{
      'reprobo': true,
      'inscrito': false,
      'dictamen': false,
    },
    elegible: false,
    titulo: 'Necesitas reinscribirte o un dictamen vigente',
    detalle: 'Para presentar ETS debes estar inscrito en el periodo en curso '
        'o tener un dictamen vigente de la COSIE o del CGC.',
    recomendacion: 'Pregunta en Gestión Escolar de ESCOM cómo solicitar tu '
        'dictamen antes de pagar.',
  ),
];
