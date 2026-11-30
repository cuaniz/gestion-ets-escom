import '../../../../core/constants/app_constants.dart';

/// Información vigente de la convocatoria de ETS en **ESCOM · IPN**.
///
/// Es configurable desde el Módulo Administrativo y se refleja automáticamente
/// en el Buscador, Mis ETS y la Guía ETS.
class ConvocatoriaEts {
  const ConvocatoriaEts({
    required this.periodo,
    required this.fechasRegistroSaes,
    required this.fechasPagoValidacion,
    required this.fechasAplicacion,
    required this.costoPorExamen,
    required this.cuentaPagoInfo,
    required this.indicacionesGenerales,
    required this.correoGestionEscolar,
  });

  /// Valores por defecto tomados del Calendario Académico IPN 2026-2027
  /// (modalidad escolarizada): inscripción a ETS el 6 y 7 de enero de 2027 y
  /// evaluación a título de suficiencia del 11 al 15 de enero de 2027.
  /// (El siguiente periodo es: inscripción 24–25 jun y aplicación 5–9 jul 2027.)
  factory ConvocatoriaEts.porDefecto() {
    return const ConvocatoriaEts(
      periodo: 'ETS Ordinario 2027-1',
      fechasRegistroSaes: '06 – 07 ene 2027',
      fechasPagoValidacion: '06 – 07 ene 2027',
      fechasAplicacion: '11 – 15 ene 2027',
      costoPorExamen: AppConstants.costoEtsPorDefecto,
      cuentaPagoInfo:
          'Realiza un solo pago compactado por el total de tus ETS en la cuenta '
          'oficial de ESCOM (ventanilla o practicaja bancaria). Anota con tinta '
          'azul en el comprobante: nombre completo, boleta y materias.',
      indicacionesGenerales:
          'Preséntate 20 minutos antes del horario asignado con tu credencial '
          'vigente del IPN (o identificación oficial) y tu comprobante de '
          'registro del SAES impreso.',
      correoGestionEscolar: AppConstants.correoSoporte,
    );
  }

  factory ConvocatoriaEts.fromJson(Map<String, dynamic> json) {
    final ConvocatoriaEts defecto = ConvocatoriaEts.porDefecto();
    return ConvocatoriaEts(
      periodo: (json['periodo'] as String?)?.trim().isNotEmpty == true
          ? json['periodo'] as String
          : defecto.periodo,
      fechasRegistroSaes:
          (json['fechasRegistroSaes'] as String?)?.trim().isNotEmpty == true
              ? json['fechasRegistroSaes'] as String
              : defecto.fechasRegistroSaes,
      fechasPagoValidacion:
          (json['fechasPagoValidacion'] as String?)?.trim().isNotEmpty == true
              ? json['fechasPagoValidacion'] as String
              : defecto.fechasPagoValidacion,
      fechasAplicacion:
          (json['fechasAplicacion'] as String?)?.trim().isNotEmpty == true
              ? json['fechasAplicacion'] as String
              : defecto.fechasAplicacion,
      costoPorExamen:
          (json['costoPorExamen'] as num?)?.toDouble() ?? defecto.costoPorExamen,
      cuentaPagoInfo:
          (json['cuentaPagoInfo'] as String?)?.trim().isNotEmpty == true
              ? json['cuentaPagoInfo'] as String
              : defecto.cuentaPagoInfo,
      indicacionesGenerales:
          (json['indicacionesGenerales'] as String?)?.trim().isNotEmpty == true
              ? json['indicacionesGenerales'] as String
              : defecto.indicacionesGenerales,
      correoGestionEscolar:
          (json['correoGestionEscolar'] as String?)?.trim().isNotEmpty == true
              ? json['correoGestionEscolar'] as String
              : defecto.correoGestionEscolar,
    );
  }

  final String periodo;
  final String fechasRegistroSaes;
  final String fechasPagoValidacion;
  final String fechasAplicacion;
  final double costoPorExamen;
  final String cuentaPagoInfo;
  final String indicacionesGenerales;
  final String correoGestionEscolar;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'periodo': periodo,
      'fechasRegistroSaes': fechasRegistroSaes,
      'fechasPagoValidacion': fechasPagoValidacion,
      'fechasAplicacion': fechasAplicacion,
      'costoPorExamen': costoPorExamen,
      'cuentaPagoInfo': cuentaPagoInfo,
      'indicacionesGenerales': indicacionesGenerales,
      'correoGestionEscolar': correoGestionEscolar,
    };
  }

  ConvocatoriaEts copyWith({
    String? periodo,
    String? fechasRegistroSaes,
    String? fechasPagoValidacion,
    String? fechasAplicacion,
    double? costoPorExamen,
    String? cuentaPagoInfo,
    String? indicacionesGenerales,
    String? correoGestionEscolar,
  }) {
    return ConvocatoriaEts(
      periodo: periodo ?? this.periodo,
      fechasRegistroSaes: fechasRegistroSaes ?? this.fechasRegistroSaes,
      fechasPagoValidacion: fechasPagoValidacion ?? this.fechasPagoValidacion,
      fechasAplicacion: fechasAplicacion ?? this.fechasAplicacion,
      costoPorExamen: costoPorExamen ?? this.costoPorExamen,
      cuentaPagoInfo: cuentaPagoInfo ?? this.cuentaPagoInfo,
      indicacionesGenerales:
          indicacionesGenerales ?? this.indicacionesGenerales,
      correoGestionEscolar: correoGestionEscolar ?? this.correoGestionEscolar,
    );
  }
}

/// Estado individual del trámite de inscripción para un ETS agregado por el alumno.
enum PasoTramiteEts {
  pendiente('Por registrar', 0),
  pagado('Pagado', 1),
  registradoSaes('En SAES', 2),
  validado('Validado', 3),
  presentado('Presentado', 4);

  const PasoTramiteEts(this.etiqueta, this.orden);

  final String etiqueta;
  final int orden;

  static PasoTramiteEts desdeNombre(String? valor) {
    return PasoTramiteEts.values.firstWhere(
      (PasoTramiteEts p) => p.name == valor,
      orElse: () => PasoTramiteEts.pendiente,
    );
  }
}

/// Control personal del estudiante para un ETS guardado en **Mis ETS**:
/// avance del trámite, comprobantes de SAES impresos, foto de comprobante,
/// folio y calificación.
class SeguimientoExamen {
  const SeguimientoExamen({
    required this.examenId,
    this.paso = PasoTramiteEts.pendiente,
    this.folioSaes = '',
    this.comprobanteImpreso = false,
    this.comprobanteFotoPath = '',
    this.calificacion,
    this.notas = '',
  });

  factory SeguimientoExamen.fromJson(Map<String, dynamic> json) {
    return SeguimientoExamen(
      examenId: json['examenId']?.toString() ?? '',
      paso: PasoTramiteEts.desdeNombre(json['paso'] as String?),
      folioSaes: json['folioSaes'] as String? ?? '',
      comprobanteImpreso: json['comprobanteImpreso'] as bool? ?? false,
      comprobanteFotoPath: json['comprobanteFotoPath'] as String? ?? '',
      calificacion: (json['calificacion'] as num?)?.toDouble(),
      notas: json['notas'] as String? ?? '',
    );
  }

  final String examenId;
  final PasoTramiteEts paso;
  final String folioSaes;
  final bool comprobanteImpreso;
  final String comprobanteFotoPath;
  final double? calificacion;
  final String notas;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'examenId': examenId,
      'paso': paso.name,
      'folioSaes': folioSaes,
      'comprobanteImpreso': comprobanteImpreso,
      'comprobanteFotoPath': comprobanteFotoPath,
      'calificacion': calificacion,
      'notas': notas,
    };
  }

  SeguimientoExamen copyWith({
    PasoTramiteEts? paso,
    String? folioSaes,
    bool? comprobanteImpreso,
    String? comprobanteFotoPath,
    double? calificacion,
    bool limpiarCalificacion = false,
    String? notas,
  }) {
    return SeguimientoExamen(
      examenId: examenId,
      paso: paso ?? this.paso,
      folioSaes: folioSaes ?? this.folioSaes,
      comprobanteImpreso: comprobanteImpreso ?? this.comprobanteImpreso,
      comprobanteFotoPath: comprobanteFotoPath ?? this.comprobanteFotoPath,
      calificacion:
          limpiarCalificacion ? null : (calificacion ?? this.calificacion),
      notas: notas ?? this.notas,
    );
  }
}

/// Datos opcionales del estudiante guardados localmente para mostrar su perfil,
/// avatar y boleta en **Mis ETS**, **Perfil** y en el PDF exportado.
class PerfilAlumnoEts {
  const PerfilAlumnoEts({
    this.nombre = '',
    this.boleta = '',
    this.avatarPath = '',
  });

  factory PerfilAlumnoEts.fromJson(Map<String, dynamic> json) {
    return PerfilAlumnoEts(
      nombre: json['nombre'] as String? ?? '',
      boleta: json['boleta'] as String? ?? '',
      avatarPath: json['avatarPath'] as String? ?? '',
    );
  }

  final String nombre;
  final String boleta;
  final String avatarPath;

  bool get tieneDatos =>
      nombre.trim().isNotEmpty ||
      boleta.trim().isNotEmpty ||
      avatarPath.trim().isNotEmpty;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'nombre': nombre,
      'boleta': boleta,
      'avatarPath': avatarPath,
    };
  }

  PerfilAlumnoEts copyWith({
    String? nombre,
    String? boleta,
    String? avatarPath,
  }) {
    return PerfilAlumnoEts(
      nombre: nombre ?? this.nombre,
      boleta: boleta ?? this.boleta,
      avatarPath: avatarPath ?? this.avatarPath,
    );
  }
}

/// Paso del checklist oficial para tramitar ETS en el IPN / ESCOM.
class PasoChecklistInfo {
  const PasoChecklistInfo({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.referencia,
  });

  final String id;
  final String titulo;
  final String descripcion;
  final String referencia;
}

/// Catálogo fijo de los 5 pasos del proceso de ETS en **ESCOM · IPN**.
abstract final class ChecklistOficialEts {
  static const List<PasoChecklistInfo> pasos = <PasoChecklistInfo>[
    PasoChecklistInfo(
      id: 'verificar_saes',
      titulo: '1. Verificar materias en Estado General (SAES)',
      descripcion:
          'Confirma que cada unidad de aprendizaje aparezca como no acreditada '
          'y que ya la cursaste previamente, o cuenta con dictamen vigente de COSIE/CGC.',
      referencia: 'Reglamento General de Estudios IPN · Art. 48',
    ),
    PasoChecklistInfo(
      id: 'pago_compactado',
      titulo: '2. Realizar pago compactado de derechos',
      descripcion:
          'Paga en un solo depósito el total (cantidad de ETS × costo vigente). '
          'Anota al reverso con tinta azul: nombre completo, boleta y materias.',
      referencia: 'Recursos Financieros · ESCOM',
    ),
    PasoChecklistInfo(
      id: 'registro_saes',
      titulo: '3. Registrar ETS en SAES sin traslapes',
      descripcion:
          'Inscribe tus materias en las fechas de convocatoria. Revisa que '
          'ningún horario se empalme; si ocurre un traslape, ajusta el turno en SAES.',
      referencia: 'SAES ESCOM · Registro en línea',
    ),
    PasoChecklistInfo(
      id: 'validar_gestion',
      titulo: '4. Imprimir comprobantes y validar trámite',
      descripcion:
          'Imprime dos comprobantes de registro de ETS del SAES y entrega/valida '
          'junto con tu voucher original en Gestión Escolar según indique la circular.',
      referencia: 'Gestión Escolar · ESCOM',
    ),
    PasoChecklistInfo(
      id: 'presentar_examen',
      titulo: '5. Presentarse 20 min antes con documentos',
      descripcion:
          'Acude al salón o laboratorio asignado con tu credencial vigente del IPN '
          '(o identificación oficial) y tu comprobante de registro impreso.',
      referencia: 'Día de aplicación del ETS',
    ),
  ];
}

