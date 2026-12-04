import 'cambio_examen.dart';

export 'cambio_examen.dart';

/// Turno en el que se aplica un examen.
enum Turno {
  matutino('Matutino'),
  vespertino('Vespertino');

  const Turno(this.etiqueta);

  final String etiqueta;

  static Turno desdeTexto(String valor) {
    return Turno.values.firstWhere(
      (Turno t) => t.etiqueta.toLowerCase() == valor.toLowerCase(),
      orElse: () => Turno.matutino,
    );
  }
}

/// Tipo de periodo en el que se oferta un ETS en el IPN:
/// - [ordinario]: periodo regular al cierre de semestre.
/// - [especial]: convocatoria especial / fuera de calendario (dictamen COSIE/CGC).
enum TipoPeriodoEts {
  ordinario('Ordinario'),
  especial('Especial');

  const TipoPeriodoEts(this.etiqueta);

  final String etiqueta;

  static TipoPeriodoEts desdeTexto(String valor) {
    final String normalizado = valor.trim().toLowerCase();
    if (normalizado.contains('especial') || normalizado.contains('fuera')) {
      return TipoPeriodoEts.especial;
    }
    return TipoPeriodoEts.ordinario;
  }
}

/// Entidad de dominio: un Examen a Título de Suficiencia (ETS).
///
/// Reúne la información que el módulo público debe mostrar en la tabla de
/// resultados (Materia, Fecha, Turno, Salón, Profesor evaluador), detalles
/// académicos específicos de ESCOM-IPN (periodo, academia, indicaciones) y
/// los datos que el módulo administrativo gestiona mediante el CRUD completo.
class Examen {
  const Examen({
    required this.id,
    required this.unidadAprendizaje,
    required this.carreraId,
    required this.carreraNombre,
    required this.semestre,
    required this.fecha,
    required this.turno,
    required this.salonId,
    required this.salonNombre,
    required this.profesorEvaluador,
    this.tipoPeriodo = TipoPeriodoEts.ordinario,
    this.academia = '',
    this.indicaciones = '',
    this.proyectoUrl = '',
    this.guiaUrl = '',
    this.notaProfesor = '',
    this.plan = '',
    this.periodo = '',
    this.coordinadorCorreo = '',
    this.salonAnterior = '',
    this.requiereProyecto,
    this.requiereCorreo = false,
    this.cambios = const <CambioExamen>[],
  });

  final String id;

  /// "Materia" mostrada en el buscador y la tabla de resultados.
  final String unidadAprendizaje;

  final String carreraId;
  final String carreraNombre;
  final int semestre;
  final DateTime fecha;
  final Turno turno;

  final String salonId;

  /// Nombre completo del salón ("Edificio · Salón"), denormalizado para
  /// poder mostrarse sin consultas adicionales cuando se trabaja offline.
  final String salonNombre;

  final String profesorEvaluador;

  /// Tipo de periodo oficial del ETS (Ordinario o Especial / Fuera de calendario).
  final TipoPeriodoEts tipoPeriodo;

  /// Academia responsable de la evaluación (p. ej. "Academia de Programación").
  final String academia;

  /// Indicaciones particulares para el sustentante (materiales, práctica previa, etc.).
  final String indicaciones;

  /// Enlace al proyecto que el profesor solicita entregar (vacío si no lo cargó).
  final String proyectoUrl;

  /// Enlace a la guía de estudio del ETS (vacío si el profesor no la cargó).
  final String guiaUrl;

  /// Nota libre del profesor para los sustentantes (vacía si no dejó ninguna).
  final String notaProfesor;

  /// Plan de estudios (p. ej. `2020`), tal como lo publica el calendario
  /// oficial. Vacío en exámenes capturados a mano antes de la versión 7.
  final String plan;

  /// Semestre escolar del calendario, p. ej. `2026-2`.
  final String periodo;

  /// Correo del coordinador del ETS (para escribirle desde el detalle).
  final String coordinadorCorreo;

  /// Salón anterior cuando el calendario oficial anuncia un cambio
  /// (`4113-->CAMBIA A 2105/LS2`); vacío si no hubo cambio.
  final String salonAnterior;

  /// Según la nota del coordinador: `true` si se requiere proyecto, `false`
  /// si dice que no, `null` si no lo menciona.
  final bool? requiereProyecto;

  /// `true` si la nota pide enviar un correo (p. ej. para recibir el
  /// proyecto).
  final bool requiereCorreo;

  /// Historial de cambios del calendario oficial (fecha, horario, salón o
  /// nota), del más viejo al más reciente. Vacío si nunca cambió.
  final List<CambioExamen> cambios;

  /// El calendario oficial no publica el semestre: se deduce de los planes
  /// de estudio y vale 0 cuando la materia no aparece (p. ej. optativas).
  bool get tieneSemestre => semestre > 0;

  bool get huboCambioDeSalon => salonAnterior.trim().isNotEmpty;

  bool get tieneProyecto => proyectoUrl.trim().isNotEmpty;
  bool get tieneGuia => guiaUrl.trim().isNotEmpty;
  bool get tieneNota => notaProfesor.trim().isNotEmpty;

  /// `true` si el profesor cargó al menos uno de: proyecto, guía o nota.
  bool get tieneMaterialProfesor => tieneProyecto || tieneGuia || tieneNota;

  Examen copyWith({
    String? id,
    String? unidadAprendizaje,
    String? carreraId,
    String? carreraNombre,
    int? semestre,
    DateTime? fecha,
    Turno? turno,
    String? salonId,
    String? salonNombre,
    String? profesorEvaluador,
    TipoPeriodoEts? tipoPeriodo,
    String? academia,
    String? indicaciones,
    String? proyectoUrl,
    String? guiaUrl,
    String? notaProfesor,
    String? plan,
    String? periodo,
    String? coordinadorCorreo,
    String? salonAnterior,
    bool? requiereProyecto,
    bool? requiereCorreo,
    List<CambioExamen>? cambios,
  }) {
    return Examen(
      id: id ?? this.id,
      unidadAprendizaje: unidadAprendizaje ?? this.unidadAprendizaje,
      carreraId: carreraId ?? this.carreraId,
      carreraNombre: carreraNombre ?? this.carreraNombre,
      semestre: semestre ?? this.semestre,
      fecha: fecha ?? this.fecha,
      turno: turno ?? this.turno,
      salonId: salonId ?? this.salonId,
      salonNombre: salonNombre ?? this.salonNombre,
      profesorEvaluador: profesorEvaluador ?? this.profesorEvaluador,
      tipoPeriodo: tipoPeriodo ?? this.tipoPeriodo,
      academia: academia ?? this.academia,
      indicaciones: indicaciones ?? this.indicaciones,
      proyectoUrl: proyectoUrl ?? this.proyectoUrl,
      guiaUrl: guiaUrl ?? this.guiaUrl,
      notaProfesor: notaProfesor ?? this.notaProfesor,
      plan: plan ?? this.plan,
      periodo: periodo ?? this.periodo,
      coordinadorCorreo: coordinadorCorreo ?? this.coordinadorCorreo,
      salonAnterior: salonAnterior ?? this.salonAnterior,
      requiereProyecto: requiereProyecto ?? this.requiereProyecto,
      requiereCorreo: requiereCorreo ?? this.requiereCorreo,
      cambios: cambios ?? this.cambios,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Examen && other.id == id);

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Examen($unidadAprendizaje — ${fecha.toIso8601String()})';
}
