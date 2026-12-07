import '../../exams/domain/entities/examen.dart';

/// Conteo de exámenes agrupados por una etiqueta (carrera, turno, etc.),
/// usado para alimentar las gráficas de barras del panel de control.
class ConteoPorEtiqueta {
  const ConteoPorEtiqueta({required this.etiqueta, required this.total});

  final String etiqueta;
  final int total;
}

/// Estadísticas rápidas del **Panel de Control (Dashboard)** administrativo:
/// totales, próximos exámenes y desgloses por carrera y turno.
///
/// Se calcula a partir de la oferta de exámenes ya cargada — es lógica de
/// negocio pura (sin acceso a datos), por lo que vive en el dominio.
class EstadisticasDashboard {
  const EstadisticasDashboard({
    required this.totalExamenes,
    required this.examenesPorCarrera,
    required this.examenesPorTurno,
    required this.proximosExamenes,
    this.totalMaterias = 0,
    this.examenesPorTipo = const <ConteoPorEtiqueta>[],
    this.examenesPorDia = const <ConteoPorEtiqueta>[],
  });

  factory EstadisticasDashboard.calcular(List<Examen> examenes) {
    final Map<String, int> porCarrera = <String, int>{};
    final Map<String, int> porTurno = <String, int>{};
    final Map<String, int> porTipo = <String, int>{};
    final Map<DateTime, int> porDia = <DateTime, int>{};
    // Una materia del calendario oficial puede tener varios horarios (uno
    // por turno) y cada horario es un examen; aquí se cuentan una sola vez.
    final Set<String> materias = <String>{};

    for (final Examen examen in examenes) {
      materias.add(
        '${examen.periodo}|${examen.carreraId}|${examen.unidadAprendizaje}',
      );
      porCarrera.update(examen.carreraNombre, (int v) => v + 1,
          ifAbsent: () => 1);
      porTurno.update(examen.turno.etiqueta, (int v) => v + 1,
          ifAbsent: () => 1);
      porTipo.update(examen.tipoPeriodo.etiqueta, (int v) => v + 1,
          ifAbsent: () => 1);
      final DateTime dia =
          DateTime(examen.fecha.year, examen.fecha.month, examen.fecha.day);
      porDia.update(dia, (int v) => v + 1, ifAbsent: () => 1);
    }

    final DateTime ahora = DateTime.now();
    final List<Examen> proximos = examenes
        .where((Examen e) => e.fecha.isAfter(ahora))
        .toList()
      ..sort((Examen a, Examen b) => a.fecha.compareTo(b.fecha));

    final List<DateTime> diasOrdenados = porDia.keys.toList()..sort();

    return EstadisticasDashboard(
      totalExamenes: examenes.length,
      totalMaterias: materias.length,
      examenesPorCarrera: porCarrera.entries
          .map((MapEntry<String, int> e) =>
              ConteoPorEtiqueta(etiqueta: e.key, total: e.value))
          .toList()
        ..sort((ConteoPorEtiqueta a, ConteoPorEtiqueta b) =>
            b.total.compareTo(a.total)),
      examenesPorTurno: porTurno.entries
          .map((MapEntry<String, int> e) =>
              ConteoPorEtiqueta(etiqueta: e.key, total: e.value))
          .toList(),
      examenesPorTipo: porTipo.entries
          .map((MapEntry<String, int> e) =>
              ConteoPorEtiqueta(etiqueta: e.key, total: e.value))
          .toList(),
      examenesPorDia: diasOrdenados
          .map((DateTime d) => ConteoPorEtiqueta(
                etiqueta:
                    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}',
                total: porDia[d] ?? 0,
              ))
          .toList(),
      proximosExamenes: proximos.take(5).toList(),
    );
  }

  final int totalExamenes;

  /// Materias distintas (periodo, carrera y nombre). Es menor que
  /// [totalExamenes] cuando una materia tiene varios horarios.
  final int totalMaterias;
  final List<ConteoPorEtiqueta> examenesPorCarrera;
  final List<ConteoPorEtiqueta> examenesPorTurno;
  final List<ConteoPorEtiqueta> examenesPorTipo;
  final List<ConteoPorEtiqueta> examenesPorDia;
  final List<Examen> proximosExamenes;
}
