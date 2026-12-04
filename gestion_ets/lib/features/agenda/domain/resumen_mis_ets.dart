import '../../../core/constants/app_constants.dart';
import '../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../ets_process/domain/services/calculadora_ets.dart';
import '../../exams/domain/entities/examen.dart';

/// `true` si dos ETS **caen el mismo día y en el mismo turno** (matutino o
/// vespertino): así no se pueden presentar los dos.
bool seTraslapan(Examen a, Examen b) =>
    a.id != b.id &&
    a.turno == b.turno &&
    a.fecha.year == b.fecha.year &&
    a.fecha.month == b.fecha.month &&
    a.fecha.day == b.fecha.day;

/// Texto de la cuenta regresiva al inicio de un examen:
/// `Faltan 5 d 4 h`, `Faltan 3 h 20 min`, `Faltan 25 min` o `En curso`.
String textoCuentaRegresiva(Duration falta) {
  if (falta <= Duration.zero) {
    return 'En curso';
  }
  final int dias = falta.inDays;
  final int horas = falta.inHours % 24;
  final int minutos = falta.inMinutes % 60;
  if (dias > 0) {
    return horas == 0 ? 'Faltan $dias d' : 'Faltan $dias d $horas h';
  }
  if (falta.inHours > 0) {
    return minutos == 0 ? 'Faltan $horas h' : 'Faltan $horas h $minutos min';
  }
  return 'Faltan ${falta.inMinutes < 1 ? 1 : falta.inMinutes} min';
}

/// Dos ETS del alumno que caen el mismo día y turno.
class TraslapeEts {
  const TraslapeEts(this.a, this.b);

  final Examen a;
  final Examen b;
}

/// ETS del alumno de un mismo día, para la agenda de Inicio.
class DiaDeEts {
  const DiaDeEts(this.dia, this.examenes);

  /// Fecha a medianoche.
  final DateTime dia;
  final List<Examen> examenes;
}

/// Resumen de **Mis ETS** que alimenta la pantalla de Inicio. Es puro (no
/// depende de Flutter ni de providers) para poder probarse con facilidad.
class ResumenMisEts {
  const ResumenMisEts._({
    required this.examenes,
    required this.proximo,
    required this.diasParaProximo,
    required this.totalPago,
    required this.registradosEnSaes,
    required this.sinRegistrar,
    required this.traslapes,
    required this.porDia,
  });

  factory ResumenMisEts.calcular({
    required List<Examen> examenes,
    required Map<String, SeguimientoExamen> seguimientos,
    required double costoPorExamen,
    required DateTime ahora,
  }) {
    final List<Examen> ordenados = List<Examen>.of(examenes)
      ..sort((Examen a, Examen b) => a.fecha.compareTo(b.fecha));

    // Próximo ETS: el primero que aún no termina (se considera la duración).
    const Duration duracion = Duration(hours: AppConstants.duracionExamenHoras);
    Examen? proximo;
    for (final Examen e in ordenados) {
      if (e.fecha.add(duracion).isAfter(ahora)) {
        proximo = e;
        break;
      }
    }
    final int? dias = proximo == null
        ? null
        : _soloDia(proximo.fecha).difference(_soloDia(ahora)).inDays;

    int registrados = 0;
    final List<Examen> sinRegistrar = <Examen>[];
    for (final Examen e in ordenados) {
      final PasoTramiteEts paso =
          seguimientos[e.id]?.paso ?? PasoTramiteEts.pendiente;
      if (paso.estaInscrito) {
        registrados++;
      } else {
        sinRegistrar.add(e);
      }
    }

    final List<TraslapeEts> traslapes = <TraslapeEts>[];
    for (int i = 0; i < ordenados.length; i++) {
      for (int j = i + 1; j < ordenados.length; j++) {
        final Examen a = ordenados[i];
        final Examen b = ordenados[j];
        if (seTraslapan(a, b)) {
          traslapes.add(TraslapeEts(a, b));
        }
      }
    }

    final List<DiaDeEts> porDia = <DiaDeEts>[];
    for (final Examen e in ordenados) {
      final DateTime dia = _soloDia(e.fecha);
      if (porDia.isNotEmpty && porDia.last.dia == dia) {
        porDia.last.examenes.add(e);
      } else {
        porDia.add(DiaDeEts(dia, <Examen>[e]));
      }
    }

    return ResumenMisEts._(
      examenes: ordenados,
      proximo: proximo,
      diasParaProximo: dias,
      totalPago: CalculadoraEts.calcularPagoCompactado(
        ordenados.length,
        costoPorExamen,
      ),
      registradosEnSaes: registrados,
      sinRegistrar: sinRegistrar,
      traslapes: traslapes,
      porDia: porDia,
    );
  }

  /// ETS del alumno ordenados por fecha.
  final List<Examen> examenes;

  /// Próximo ETS por presentar; `null` si ya pasaron todos (o no hay).
  final Examen? proximo;

  /// Días naturales que faltan para [proximo] (0 = hoy, 1 = mañana).
  final int? diasParaProximo;

  final double totalPago;

  /// ETS ya inscritos en ventanilla (o un paso posterior).
  final int registradosEnSaes;

  /// ETS que aún no se inscriben (por preparar o solo pagados).
  final List<Examen> sinRegistrar;

  final List<TraslapeEts> traslapes;

  /// Agenda agrupada por día, en orden cronológico.
  final List<DiaDeEts> porDia;

  bool get estaVacio => examenes.isEmpty;

  /// `true` si hay ETS pero todos ya se presentaron.
  bool get todosPresentados => examenes.isNotEmpty && proximo == null;

  /// Texto corto para la cuenta regresiva: "Hoy", "Mañana", "En 5 días".
  String? get textoCuentaRegresiva {
    final int? d = diasParaProximo;
    if (d == null) {
      return null;
    }
    if (d <= 0) {
      return 'Hoy';
    }
    if (d == 1) {
      return 'Mañana';
    }
    return 'En $d días';
  }

  static DateTime _soloDia(DateTime f) => DateTime(f.year, f.month, f.day);
}
