/// Reglas de moderación compartidas por el contenido que escriben los
/// alumnos (tips de F3.1 y grupos de estudio de F3.2).
///
/// Cada cuenta puede reportar una vez. Con [umbralReportes] reportes de
/// cuentas distintas el contenido se oculta solo, hasta que el administrador
/// lo revise en Panel → "Reportes".
library;

/// Reportes con los que se oculta solo. Debe coincidir con `firestore.rules`.
const int umbralReportes = 3;

/// `true` si, después de un reporte que deja [reportes] reportes, el
/// contenido debe quedar oculto. Uno revisado por el administrador ya no se
/// oculta solo.
bool ocultoTrasReporte({
  required bool ocultoAntes,
  required bool revisado,
  required int reportes,
}) =>
    ocultoAntes || (!revisado && reportes >= umbralReportes);
