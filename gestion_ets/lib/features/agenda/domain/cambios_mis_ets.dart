import '../../../core/utils/date_formatter.dart';
import '../../exams/domain/entities/examen.dart';

/// **Detector de cambios de Mis ETS** (F2.1): compara los exámenes de Mis
/// ETS antes y después de descargar el calendario y describe lo que cambió
/// para avisarle al alumno con una notificación local.

/// Lo que cambió en un examen de Mis ETS.
class CambioMisEts {
  const CambioMisEts({
    required this.examenId,
    required this.materia,
    required this.descripcion,
    this.cambioFecha = false,
    this.retirado = false,
  });

  final String examenId;
  final String materia;

  /// Texto para la notificación, p. ej.
  /// `Sistemas Operativos cambió del salón 4113 al 2105`.
  final String descripcion;

  /// `true` si cambió el día o la hora: hay que reprogramar recordatorios.
  final bool cambioFecha;

  /// `true` si el examen ya no aparece en el calendario.
  final bool retirado;
}

/// Compara [antes] y [despues] (id → examen) y devuelve un cambio por cada
/// examen de [antes] que cambió de salón, fecha u hora, o nota, o que ya no
/// está. Los exámenes de prueba del sembrador (sin periodo) que desaparecen
/// no cuentan: los reemplaza el calendario real.
List<CambioMisEts> detectarCambiosMisEts(
  Map<String, Examen> antes,
  Map<String, Examen> despues,
) {
  final List<CambioMisEts> cambios = <CambioMisEts>[];
  for (final Examen viejo in antes.values) {
    final Examen? nuevo = despues[viejo.id];
    final String materia = viejo.unidadAprendizaje;
    if (nuevo == null) {
      if (viejo.periodo.isNotEmpty) {
        cambios.add(CambioMisEts(
          examenId: viejo.id,
          materia: materia,
          descripcion: '$materia ya no aparece en el calendario oficial',
          retirado: true,
        ));
      }
      continue;
    }
    final List<String> partes = <String>[];
    if (viejo.salonNombre.trim() != nuevo.salonNombre.trim()) {
      partes.add('cambió del salón ${viejo.salonNombre} al ${nuevo.salonNombre}');
    }
    final bool cambioFecha = viejo.fecha != nuevo.fecha;
    if (cambioFecha) {
      partes.add('cambió al ${DateFormatter.diaCorto(nuevo.fecha)} a las '
          '${DateFormatter.hora(nuevo.fecha)}');
    }
    if (viejo.notaProfesor.trim() != nuevo.notaProfesor.trim()) {
      partes.add('tiene una nota nueva del coordinador');
    }
    if (partes.isNotEmpty) {
      cambios.add(CambioMisEts(
        examenId: viejo.id,
        materia: materia,
        descripcion: '$materia ${partes.join(', ')}',
        cambioFecha: cambioFecha,
      ));
    }
  }
  return cambios;
}

/// Título y cuerpo de la notificación para [cambios] (no vacía).
({String titulo, String cuerpo}) textoNotificacionCambios(
  List<CambioMisEts> cambios,
) =>
    (
      titulo: cambios.length == 1
          ? 'Cambió un ETS de Mis ETS'
          : 'Cambiaron ${cambios.length} ETS de Mis ETS',
      cuerpo: cambios.map((CambioMisEts c) => c.descripcion).join('\n'),
    );
