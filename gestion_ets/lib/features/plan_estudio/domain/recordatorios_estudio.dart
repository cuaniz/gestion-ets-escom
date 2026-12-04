import '../../exams/domain/entities/examen.dart';
import 'plan_estudio.dart';

/// Un recordatorio diario de estudio por programar.
class RecordatorioEstudio {
  const RecordatorioEstudio({
    required this.dia,
    required this.fechaHora,
    required this.titulo,
    required this.cuerpo,
  });

  /// Día (a medianoche) al que corresponde; sirve para el id.
  final DateTime dia;
  final DateTime fechaHora;
  final String titulo;
  final String cuerpo;
}

/// Cuántos días hacia adelante se programan (se vuelven a calcular cada vez
/// que se abre la app o cambia el plan).
const int diasRecordatoriosEstudio = 14;

/// Un recordatorio por día, a la hora elegida ([minutosDelDia], p. ej.
/// 19:00 = 1140), con los temas que tocan ese día de **todos** los planes.
/// Solo días futuros (si hoy ya pasó la hora, empieza mañana) y solo
/// exámenes de [examenes] (Mis ETS) que no han pasado.
List<RecordatorioEstudio> planificarRecordatoriosEstudio({
  required Map<String, PlanEstudio> planes,
  required List<Examen> examenes,
  required DateTime ahora,
  required int minutosDelDia,
}) {
  final Map<DateTime, List<String>> porDia = <DateTime, List<String>>{};
  for (final Examen e in examenes) {
    final PlanEstudio? plan = planes[e.id];
    if (plan == null) {
      continue;
    }
    repartirTemas(plan, ahora, e.fecha).forEach(
      (DateTime dia, List<TemaEstudio> temas) =>
          porDia.putIfAbsent(dia, () => <String>[]).add(
                '${e.unidadAprendizaje}: '
                '${temas.map((TemaEstudio t) => t.titulo).join(', ')}',
              ),
    );
  }

  final DateTime limite = DateTime(
    ahora.year,
    ahora.month,
    ahora.day + diasRecordatoriosEstudio,
  );
  final List<DateTime> dias = porDia.keys.toList()..sort();
  return <RecordatorioEstudio>[
    for (final DateTime dia in dias)
      if (dia.isBefore(limite))
        RecordatorioEstudio(
          dia: dia,
          fechaHora: DateTime(
            dia.year,
            dia.month,
            dia.day,
            minutosDelDia ~/ 60,
            minutosDelDia % 60,
          ),
          titulo: 'Hoy toca estudiar',
          cuerpo: porDia[dia]!.join('\n'),
        ),
  ].where((RecordatorioEstudio r) => r.fechaHora.isAfter(ahora)).toList();
}
