import '../../../../core/constants/app_constants.dart';

/// Resultado de evaluar si un estudiante cumple los requisitos reglamentarios
/// básicos del IPN para presentar un ETS.
class ResultadoElegibilidadEts {
  const ResultadoElegibilidadEts({
    required this.esElegible,
    required this.titulo,
    required this.detalle,
    required this.recomendacion,
  });

  final bool esElegible;
  final String titulo;
  final String detalle;
  final String recomendacion;
}

/// Lógica pura de dominio para cálculos y reglas de **ETS del IPN / ESCOM**.
abstract final class CalculadoraEts {
  static final RegExp _regexBoleta = RegExp(r'^\d{10}$');

  /// Calcula el monto total para el **pago compactado** de ETS.
  static double calcularPagoCompactado(int cantidadExamenes, double costoUnitario) {
    if (cantidadExamenes <= 0 || costoUnitario <= 0) {
      return 0.0;
    }
    return cantidadExamenes * costoUnitario;
  }

  /// Formatea un monto en pesos mexicanos (p. ej. `$60.00 MXN`).
  static String formatearPesos(double monto) {
    return '\$${monto.toStringAsFixed(2)} MXN';
  }

  /// Valida la boleta del IPN (10 dígitos). Una cadena vacía es válida cuando
  /// el campo es opcional; si el alumno captura valor, debe tener 10 dígitos.
  static bool esBoletaValida(String boleta, {bool obligatoria = false}) {
    final String limpia = boleta.trim();
    if (limpia.isEmpty) {
      return !obligatoria;
    }
    return _regexBoleta.hasMatch(limpia);
  }

  /// Evalúa una calificación en escala IPN (0 a 10; mínimo aprobatorio 6.0).
  static String evaluarCalificacion(double? calificacion) {
    if (calificacion == null) {
      return 'Sin calificación';
    }
    final String valor = calificacion.toStringAsFixed(
      calificacion == calificacion.roundToDouble() ? 0 : 1,
    );
    if (calificacion >= AppConstants.calificacionMinimaAprobatoria) {
      return 'Aprobado ($valor)';
    }
    return 'No acreditado ($valor)';
  }

  /// Indica si la calificación corresponde a una materia aprobada según el IPN.
  static bool estaAprobado(double? calificacion) =>
      calificacion != null &&
      calificacion >= AppConstants.calificacionMinimaAprobatoria;

  /// Verifica los requisitos clave del **Reglamento General de Estudios del IPN**
  /// (Art. 48 y disposiciones de COSIE / Gestión Escolar ESCOM).
  static ResultadoElegibilidadEts evaluarElegibilidad({
    required bool cursadaPreviamente,
    required bool inscritoODictamen,
    required bool sinTraslapes,
  }) {
    if (!cursadaPreviamente) {
      return const ResultadoElegibilidadEts(
        esElegible: false,
        titulo: 'No procede presentar ETS',
        detalle:
            'De acuerdo con el Reglamento General de Estudios del IPN, no es '
            'posible presentar a Título de Suficiencia una unidad de aprendizaje '
            'que no hayas cursado previamente.',
        recomendacion:
            'Inscribe la materia de forma ordinaria en tu reinscripción o '
            'consulta en Gestión Escolar de ESCOM tu trayectoria académica.',
      );
    }

    if (!inscritoODictamen) {
      return const ResultadoElegibilidadEts(
        esElegible: false,
        titulo: 'Requieres dictamen vigente o reinscripción',
        detalle:
            'Para inscribir ETS debes estar inscrito en el periodo escolar en '
            'curso o contar con un dictamen vigente de la COSIE o del Consejo '
            'General Consultivo (CGC).',
        recomendacion:
            'Verifica tu estatus en SAES o solicita orientación en Gestión '
            'Escolar sobre el trámite de dictamen COSIE.',
      );
    }

    if (!sinTraslapes) {
      return const ResultadoElegibilidadEts(
        esElegible: false,
        titulo: 'Ajusta horarios antes de validar',
        detalle:
            'Tienes dos o más ETS que se empalman en el mismo horario. En SAES '
            'no debes conservar exámenes traslapados.',
        recomendacion:
            'Cambia el turno (Matutino / Vespertino) de una de las materias '
            'durante los días de registro o acude a Gestión Escolar para ajuste.',
      );
    }

    return const ResultadoElegibilidadEts(
      esElegible: true,
      titulo: 'Cumples los requisitos principales para presentar ETS',
      detalle:
          'Puedes realizar el pago compactado de tus materias, registrarlas en '
          'el SAES dentro de las fechas de la convocatoria y validar tus '
          'comprobantes en ESCOM.',
      recomendacion:
          'Guarda tus materias en "Mis ETS" para calcular tu pago total, evitar '
          'traslapes y recibir recordatorios.',
    );
  }
}

