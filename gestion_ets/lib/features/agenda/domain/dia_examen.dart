import '../../../core/constants/app_constants.dart';
import '../../exams/domain/entities/examen.dart';

/// Lógica pura del **modo "día del examen"** (F2.2).

/// ETS de Mis ETS que se aplican el mismo día que [ahora], por hora.
List<Examen> examenesDelDia(List<Examen> examenes, DateTime ahora) =>
    examenes
        .where((Examen e) =>
            e.fecha.year == ahora.year &&
            e.fecha.month == ahora.month &&
            e.fecha.day == ahora.day)
        .toList()
      ..sort((Examen a, Examen b) => a.fecha.compareTo(b.fecha));

/// `true` si el examen ya terminó (se considera la duración típica).
bool examenTerminado(Examen e, DateTime ahora) => !e.fecha
    .add(const Duration(hours: AppConstants.duracionExamenHoras))
    .isAfter(ahora);

/// `true` si hoy hay al menos un ETS que todavía no termina: es cuando la
/// app abre sola la pantalla del día del examen.
bool hayExamenPendienteHoy(List<Examen> examenes, DateTime ahora) =>
    examenesDelDia(examenes, ahora)
        .any((Examen e) => !examenTerminado(e, ahora));

/// Día en texto `AAAA-MM-DD`, para recordar si ya se abrió la pantalla hoy.
String claveDia(DateTime fecha) =>
    '${fecha.year.toString().padLeft(4, '0')}-'
    '${fecha.month.toString().padLeft(2, '0')}-'
    '${fecha.day.toString().padLeft(2, '0')}';

/// Documentos personales que el alumno guarda como foto en **Mis
/// documentos**. Las fotos se quedan solo en el teléfono (no van al
/// respaldo en la nube).
enum DocumentoPersonal {
  comprobanteSaes(
    'Comprobante del SAES',
    'La hoja que imprimiste después de verificar tu inscripción.',
  ),
  fichaPago(
    'Ficha de pago',
    'El comprobante de tu pago de ETS.',
  );

  const DocumentoPersonal(this.titulo, this.descripcion);

  final String titulo;
  final String descripcion;
}
