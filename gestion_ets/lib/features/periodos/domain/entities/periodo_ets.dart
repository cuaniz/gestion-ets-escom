import '../../../exams/domain/entities/examen.dart' show TipoPeriodoEts;

/// Un periodo de ETS (p. ej. `2026-2` especial).
///
/// Lo crea el scraper cuando la página publica el calendario, con sus datos
/// (título, vigente, primer y último examen). El administrador agrega las
/// **fechas** del trámite, o crea el periodo antes de que salga en la página.
class PeriodoEts {
  const PeriodoEts({
    required this.periodo,
    required this.tipoPeriodo,
    this.titulo = '',
    this.vigente = false,
    this.totalMaterias = 0,
    this.primerExamen,
    this.ultimoExamen,
    this.ultimaRevision,
    this.inscripcionInicio,
    this.inscripcionFin,
    this.aplicacionInicio,
    this.aplicacionFin,
  });

  /// Semestre, p. ej. `2026-2`.
  final String periodo;
  final TipoPeriodoEts tipoPeriodo;

  // --- Datos del scraper (solo lectura en el panel) ---
  final String titulo;
  final bool vigente;
  final int totalMaterias;
  final DateTime? primerExamen;
  final DateTime? ultimoExamen;
  final DateTime? ultimaRevision;

  // --- Datos del administrador ---
  final DateTime? inscripcionInicio;
  final DateTime? inscripcionFin;
  final DateTime? aplicacionInicio;
  final DateTime? aplicacionFin;

  /// Id del documento, igual al que usa el scraper: `2026-2-especial`.
  String get id => idDePeriodo(periodo, tipoPeriodo);

  /// `true` si el scraper ya cargó materias de este periodo (no se borra).
  bool get tieneExamenes => totalMaterias > 0;

  String get nombre =>
      '$periodo · ${tipoPeriodo == TipoPeriodoEts.especial ? 'Especial / fuera de calendario' : 'Ordinario'}';

  PeriodoEts conFechas({
    DateTime? inscripcionInicio,
    DateTime? inscripcionFin,
    DateTime? aplicacionInicio,
    DateTime? aplicacionFin,
  }) =>
      PeriodoEts(
        periodo: periodo,
        tipoPeriodo: tipoPeriodo,
        titulo: titulo,
        vigente: vigente,
        totalMaterias: totalMaterias,
        primerExamen: primerExamen,
        ultimoExamen: ultimoExamen,
        ultimaRevision: ultimaRevision,
        inscripcionInicio: inscripcionInicio,
        inscripcionFin: inscripcionFin,
        aplicacionInicio: aplicacionInicio,
        aplicacionFin: aplicacionFin,
      );
}

String idDePeriodo(String periodo, TipoPeriodoEts tipo) =>
    '$periodo-${tipo.name}';

/// `true` si el texto es un semestre válido, p. ej. `2027-1`.
bool esPeriodoValido(String periodo) =>
    RegExp(r'^20\d{2}-[12]$').hasMatch(periodo.trim());

/// Revisa que cada rango tenga inicio antes del fin. Devuelve el mensaje de
/// error o `null` si todo está bien.
String? validarFechasPeriodo(PeriodoEts p) {
  if (p.inscripcionInicio != null &&
      p.inscripcionFin != null &&
      p.inscripcionFin!.isBefore(p.inscripcionInicio!)) {
    return 'La inscripción termina antes de empezar';
  }
  if (p.aplicacionInicio != null &&
      p.aplicacionFin != null &&
      p.aplicacionFin!.isBefore(p.aplicacionInicio!)) {
    return 'La aplicación termina antes de empezar';
  }
  return null;
}
