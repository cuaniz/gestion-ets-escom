import '../../../../core/constants/app_constants.dart';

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
}
