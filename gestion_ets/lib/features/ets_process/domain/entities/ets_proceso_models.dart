import '../../../../core/constants/app_constants.dart';
import 'elegibilidad.dart';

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

/// Estado del trámite de un ETS en **Mis ETS**, con los pasos del trámite
/// presencial de ESCOM. Los nombres internos (`registradoSaes`, `validado`)
/// se conservan para no perder lo que ya estaba guardado en el teléfono.
enum PasoTramiteEts {
  pendiente('Por preparar', 0),
  pagado('Pagado', 1),
  registradoSaes('Inscrito', 2),
  validado('Verificado en SAES', 3),
  presentado('Presentado', 4),
  resultado('Con resultado', 5);

  const PasoTramiteEts(this.etiqueta, this.orden);

  final String etiqueta;
  final int orden;

  /// `true` si ya se inscribió en ventanilla (o un paso posterior).
  bool get estaInscrito => orden >= PasoTramiteEts.registradoSaes.orden;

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

/// Un documento que el alumno debe llevar (checklist personal palomeable).
class DocumentoRequisito {
  const DocumentoRequisito({
    required this.id,
    required this.titulo,
    this.descripcion = '',
  });

  factory DocumentoRequisito.fromJson(Map<String, dynamic> json) =>
      DocumentoRequisito(
        id: json['id']?.toString() ?? '',
        titulo: json['titulo'] as String? ?? '',
        descripcion: json['descripcion'] as String? ?? '',
      );

  final String id;
  final String titulo;
  final String descripcion;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'titulo': titulo,
        'descripcion': descripcion,
      };
}

PasoChecklistInfo pasoDesdeJson(Map<String, dynamic> json) => PasoChecklistInfo(
      id: json['id']?.toString() ?? '',
      titulo: json['titulo'] as String? ?? '',
      descripcion: json['descripcion'] as String? ?? '',
      referencia: json['referencia'] as String? ?? '',
    );

Map<String, dynamic> pasoAJson(PasoChecklistInfo p) => <String, dynamic>{
      'id': p.id,
      'titulo': p.titulo,
      'descripcion': p.descripcion,
      'referencia': p.referencia,
    };

/// Contenido de la **Guía ETS**: convocatoria (fechas y costo), pasos del
/// trámite y documentos. Vive en Firestore (`contenido/guia`) para que el
/// administrador lo cambie sin publicar otra versión de la app; el teléfono
/// guarda una copia para usarla sin internet.
class GuiaTramite {
  const GuiaTramite({
    required this.convocatoria,
    required this.pasos,
    required this.documentos,
    required this.elegibilidad,
  });

  factory GuiaTramite.porDefecto() => GuiaTramite(
        convocatoria: ConvocatoriaEts.porDefecto(),
        pasos: ChecklistOficialEts.pasos,
        documentos: ChecklistOficialEts.documentos,
        elegibilidad: ReglasElegibilidad.porDefecto(),
      );

  /// Lo que falte o venga vacío se toma de [GuiaTramite.porDefecto].
  factory GuiaTramite.fromJson(Map<String, dynamic> json) {
    final GuiaTramite defecto = GuiaTramite.porDefecto();
    final Object? convocatoria = json['convocatoria'];
    final List<PasoChecklistInfo> pasos = <PasoChecklistInfo>[
      for (final Object? p in (json['pasos'] as List<Object?>?) ?? const <Object?>[])
        if (p is Map) pasoDesdeJson(Map<String, dynamic>.from(p)),
    ].where((PasoChecklistInfo p) => p.id.isNotEmpty && p.titulo.isNotEmpty).toList();
    final List<DocumentoRequisito> documentos = <DocumentoRequisito>[
      for (final Object? d in (json['documentos'] as List<Object?>?) ?? const <Object?>[])
        if (d is Map) DocumentoRequisito.fromJson(Map<String, dynamic>.from(d)),
    ].where((DocumentoRequisito d) => d.id.isNotEmpty && d.titulo.isNotEmpty).toList();
    return GuiaTramite(
      convocatoria: convocatoria is Map
          ? ConvocatoriaEts.fromJson(Map<String, dynamic>.from(convocatoria))
          : defecto.convocatoria,
      pasos: pasos.isEmpty ? defecto.pasos : pasos,
      documentos: documentos.isEmpty ? defecto.documentos : documentos,
      elegibilidad: ReglasElegibilidad.fromJson(json['elegibilidad']),
    );
  }

  final ConvocatoriaEts convocatoria;
  final List<PasoChecklistInfo> pasos;
  final List<DocumentoRequisito> documentos;

  /// Preguntas y reglas del verificador de elegibilidad (F2.4).
  final ReglasElegibilidad elegibilidad;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'convocatoria': convocatoria.toJson(),
        'pasos': pasos.map(pasoAJson).toList(),
        'documentos': documentos.map((DocumentoRequisito d) => d.toJson()).toList(),
        'elegibilidad': elegibilidad.toJson(),
      };

  GuiaTramite copyWith({
    ConvocatoriaEts? convocatoria,
    List<PasoChecklistInfo>? pasos,
    List<DocumentoRequisito>? documentos,
    ReglasElegibilidad? elegibilidad,
  }) =>
      GuiaTramite(
        convocatoria: convocatoria ?? this.convocatoria,
        pasos: pasos ?? this.pasos,
        documentos: documentos ?? this.documentos,
        elegibilidad: elegibilidad ?? this.elegibilidad,
      );
}

/// Contenido por defecto de la guía: el trámite **presencial** de ESCOM.
/// El administrador lo puede cambiar desde el panel.
abstract final class ChecklistOficialEts {
  static const List<PasoChecklistInfo> pasos = <PasoChecklistInfo>[
    PasoChecklistInfo(
      id: 'elegir_materias',
      titulo: '1. Elegir tus materias',
      descripcion:
          'Revisa en Buscar ETS la fecha, horario y salón de cada materia y '
          'agrégalas a Mis ETS. Cuida que no caigan el mismo día y turno.',
      referencia: 'Calendario oficial de ETS · ESCOM',
    ),
    PasoChecklistInfo(
      id: 'pagar',
      titulo: '2. Pagar',
      descripcion:
          'Paga el total (número de ETS × costo vigente) en un solo pago y '
          'saca copias de tu ficha de pago.',
      referencia: 'Ficha de pago · ESCOM',
    ),
    PasoChecklistInfo(
      id: 'ventanilla',
      titulo: '3. Inscribirte en ventanilla de Gestión Escolar',
      descripcion:
          'La inscripción es presencial: acude en las fechas de la '
          'convocatoria con tu ficha de pago (original y copias) y, si aplica, '
          'tu dictamen vigente.',
      referencia: 'Gestión Escolar · ESCOM',
    ),
    PasoChecklistInfo(
      id: 'verificar_saes',
      titulo: '4. Verificar en el SAES e imprimir tu comprobante',
      descripcion:
          'Después de inscribirte, revisa en el SAES que aparezcan tus ETS e '
          'imprime el comprobante.',
      referencia: 'SAES',
    ),
    PasoChecklistInfo(
      id: 'presentarse',
      titulo: '5. Presentarte con tu credencial',
      descripcion:
          'Llega 20 minutos antes al salón o laboratorio con tu credencial '
          'vigente y tu comprobante impreso.',
      referencia: 'Día del examen',
    ),
  ];

  static const List<DocumentoRequisito> documentos = <DocumentoRequisito>[
    DocumentoRequisito(
      id: 'ficha_pago',
      titulo: 'Ficha de pago (original y copias)',
      descripcion: 'Por el total de tus ETS.',
    ),
    DocumentoRequisito(
      id: 'dictamen',
      titulo: 'Dictamen vigente (si aplica)',
      descripcion: 'Solo si tu situación académica lo requiere.',
    ),
    DocumentoRequisito(
      id: 'comprobante_saes',
      titulo: 'Comprobante del SAES impreso',
      descripcion: 'Después de verificar tu inscripción.',
    ),
    DocumentoRequisito(
      id: 'credencial',
      titulo: 'Credencial vigente',
      descripcion: 'Del IPN, o identificación oficial.',
    ),
  ];
}
