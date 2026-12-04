import 'dart:convert';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_formatter.dart';
import '../../exams/domain/entities/examen.dart';

/// Datos que la app le pasa al **widget de pantalla de inicio** (F2.6).
///
/// El widget es nativo de Android (Kotlin), así que no puede leer SQLite ni
/// usar Dart: recibe un texto JSON con los próximos ETS y él solo elige cuál
/// mostrar y calcula la cuenta regresiva, aunque la app esté cerrada.

/// Clave con la que se guarda el JSON en el almacenamiento del widget. Debe
/// coincidir con `ProximoEtsWidget.kt`.
const String claveProximosEtsWidget = 'proximos_ets';

/// Cuántos ETS se mandan: si el primero ya pasó, el widget muestra el
/// siguiente sin esperar a que se abra la app.
const int maximoEtsWidget = 5;

/// Un ETS tal como lo ve el widget.
class EtsParaWidget {
  const EtsParaWidget({
    required this.materia,
    required this.cuando,
    required this.salon,
    required this.inicio,
  });

  final String materia;

  /// Día y hora ya escritos en español, p. ej. `lun 11 de ene · 09:00–11:00`.
  final String cuando;
  final String salon;
  final DateTime inicio;

  Map<String, Object> toJson() => <String, Object>{
        'materia': materia,
        'cuando': cuando,
        'salon': salon,
        // Milisegundos desde 1970: así Kotlin calcula la cuenta regresiva.
        'inicio': inicio.millisecondsSinceEpoch,
      };
}

/// Los próximos ETS de Mis ETS que todavía no terminan, en orden.
List<EtsParaWidget> proximosEtsParaWidget(
  List<Examen> examenes,
  DateTime ahora,
) {
  const Duration duracion = Duration(hours: AppConstants.duracionExamenHoras);
  final List<Examen> pendientes = examenes
      .where((Examen e) => e.fecha.add(duracion).isAfter(ahora))
      .toList()
    ..sort((Examen a, Examen b) => a.fecha.compareTo(b.fecha));
  return <EtsParaWidget>[
    for (final Examen e in pendientes.take(maximoEtsWidget))
      EtsParaWidget(
        materia: e.unidadAprendizaje,
        cuando: '${DateFormatter.diaCorto(e.fecha)} · '
            '${DateFormatter.hora(e.fecha)}–'
            '${DateFormatter.hora(e.fecha.add(duracion))}',
        salon: e.salonNombre,
        inicio: e.fecha,
      ),
  ];
}

/// JSON que se guarda para el widget (`[]` si no hay ETS próximos).
String jsonProximosEtsWidget(List<EtsParaWidget> ets) =>
    jsonEncode(ets.map((EtsParaWidget e) => e.toJson()).toList());
