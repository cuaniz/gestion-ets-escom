import '../../domain/entities/examen.dart';

/// Modelo de datos de [Examen]: añade serialización JSON robusta
/// (`fromJson`/`toJson`) para el consumo del backend REST y mapeos hacia/desde
/// la fila plana usada por la caché local en sqflite (offline-first).
class ExamenModel extends Examen {
  const ExamenModel({
    required super.id,
    required super.unidadAprendizaje,
    required super.carreraId,
    required super.carreraNombre,
    required super.semestre,
    required super.fecha,
    required super.turno,
    required super.salonId,
    required super.salonNombre,
    required super.profesorEvaluador,
    super.tipoPeriodo = TipoPeriodoEts.ordinario,
    super.academia = '',
    super.indicaciones = '',
    super.proyectoUrl = '',
    super.guiaUrl = '',
    super.notaProfesor = '',
    super.plan = '',
    super.periodo = '',
    super.coordinadorCorreo = '',
    super.salonAnterior = '',
    super.requiereProyecto,
    super.requiereCorreo = false,
    super.cambios = const <CambioExamen>[],
  });

  /// Construye el modelo a partir del JSON devuelto por el backend.
  factory ExamenModel.fromJson(Map<String, dynamic> json) {
    return ExamenModel(
      id: json['id'].toString(),
      unidadAprendizaje: json['unidadAprendizaje'] as String? ?? '',
      carreraId: json['carreraId']?.toString() ?? '',
      carreraNombre: json['carreraNombre'] as String? ?? '',
      semestre: (json['semestre'] as num?)?.toInt() ?? 1,
      fecha: DateTime.parse(json['fecha'] as String).toLocal(),
      turno: Turno.desdeTexto(json['turno'] as String? ?? Turno.matutino.etiqueta),
      salonId: json['salonId']?.toString() ?? '',
      salonNombre: json['salonNombre'] as String? ?? '',
      profesorEvaluador: json['profesorEvaluador'] as String? ?? '',
      tipoPeriodo: TipoPeriodoEts.desdeTexto(
        json['tipoPeriodo'] as String? ?? TipoPeriodoEts.ordinario.etiqueta,
      ),
      academia: json['academia'] as String? ?? '',
      indicaciones: json['indicaciones'] as String? ?? '',
      proyectoUrl: json['proyectoUrl'] as String? ?? '',
      guiaUrl: json['guiaUrl'] as String? ?? '',
      notaProfesor: json['notaProfesor'] as String? ?? '',
      plan: json['plan']?.toString() ?? '',
      periodo: json['periodo']?.toString() ?? '',
      coordinadorCorreo: json['coordinadorCorreo'] as String? ?? '',
      salonAnterior: json['salonAnterior'] as String? ?? '',
      requiereProyecto: json['requiereProyecto'] as bool?,
      requiereCorreo: json['requiereCorreo'] as bool? ?? false,
      cambios: CambioExamen.listaDesde(json['cambios']),
    );
  }

  /// Serializa el examen para enviarlo al backend (alta/edición).
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'unidadAprendizaje': unidadAprendizaje,
      'carreraId': carreraId,
      'carreraNombre': carreraNombre,
      'semestre': semestre,
      'fecha': fecha.toUtc().toIso8601String(),
      'turno': turno.etiqueta,
      'salonId': salonId,
      'salonNombre': salonNombre,
      'profesorEvaluador': profesorEvaluador,
      'tipoPeriodo': tipoPeriodo.etiqueta,
      'academia': academia,
      'indicaciones': indicaciones,
      'proyectoUrl': proyectoUrl,
      'guiaUrl': guiaUrl,
      'notaProfesor': notaProfesor,
      'plan': plan,
      'periodo': periodo,
      'coordinadorCorreo': coordinadorCorreo,
      'salonAnterior': salonAnterior,
      'requiereProyecto': requiereProyecto,
      'requiereCorreo': requiereCorreo,
      'cambios': cambios.map((CambioExamen c) => c.toJson()).toList(),
    };
  }

  /// Fila plana para la tabla `examenes` de sqflite (caché offline-first).
  Map<String, dynamic> aFilaLocal() {
    return <String, dynamic>{
      'id': id,
      'unidad_aprendizaje': unidadAprendizaje,
      'carrera_id': carreraId,
      'carrera_nombre': carreraNombre,
      'semestre': semestre,
      'fecha': fecha.toUtc().toIso8601String(),
      'turno': turno.etiqueta,
      'salon_id': salonId,
      'salon_nombre': salonNombre,
      'profesor_evaluador': profesorEvaluador,
      'tipo_periodo': tipoPeriodo.etiqueta,
      'academia': academia,
      'indicaciones': indicaciones,
      'proyecto_url': proyectoUrl,
      'guia_url': guiaUrl,
      'nota_profesor': notaProfesor,
      'plan': plan,
      'periodo': periodo,
      'coordinador_correo': coordinadorCorreo,
      'salon_anterior': salonAnterior,
      // SQLite no tiene booleanos: 1/0, y NULL cuando no se sabe.
      'requiere_proyecto':
          requiereProyecto == null ? null : (requiereProyecto! ? 1 : 0),
      'requiere_correo': requiereCorreo ? 1 : 0,
      'cambios': CambioExamen.listaAJson(cambios),
    };
  }

  factory ExamenModel.desdeFilaLocal(Map<String, dynamic> fila) {
    return ExamenModel(
      id: fila['id'] as String,
      unidadAprendizaje: fila['unidad_aprendizaje'] as String,
      carreraId: fila['carrera_id'] as String,
      carreraNombre: fila['carrera_nombre'] as String,
      semestre: fila['semestre'] as int,
      fecha: DateTime.parse(fila['fecha'] as String).toLocal(),
      turno: Turno.desdeTexto(fila['turno'] as String),
      salonId: fila['salon_id'] as String,
      salonNombre: fila['salon_nombre'] as String,
      profesorEvaluador: fila['profesor_evaluador'] as String,
      tipoPeriodo: TipoPeriodoEts.desdeTexto(
        fila['tipo_periodo'] as String? ?? TipoPeriodoEts.ordinario.etiqueta,
      ),
      academia: fila['academia'] as String? ?? '',
      indicaciones: fila['indicaciones'] as String? ?? '',
      proyectoUrl: fila['proyecto_url'] as String? ?? '',
      guiaUrl: fila['guia_url'] as String? ?? '',
      notaProfesor: fila['nota_profesor'] as String? ?? '',
      plan: fila['plan'] as String? ?? '',
      periodo: fila['periodo'] as String? ?? '',
      coordinadorCorreo: fila['coordinador_correo'] as String? ?? '',
      salonAnterior: fila['salon_anterior'] as String? ?? '',
      requiereProyecto: switch (fila['requiere_proyecto']) {
        1 => true,
        0 => false,
        _ => null,
      },
      requiereCorreo: fila['requiere_correo'] == 1,
      cambios: CambioExamen.listaDesdeJson(fila['cambios'] as String?),
    );
  }

  factory ExamenModel.desdeEntidad(Examen examen) {
    return ExamenModel(
      id: examen.id,
      unidadAprendizaje: examen.unidadAprendizaje,
      carreraId: examen.carreraId,
      carreraNombre: examen.carreraNombre,
      semestre: examen.semestre,
      fecha: examen.fecha,
      turno: examen.turno,
      salonId: examen.salonId,
      salonNombre: examen.salonNombre,
      profesorEvaluador: examen.profesorEvaluador,
      tipoPeriodo: examen.tipoPeriodo,
      academia: examen.academia,
      indicaciones: examen.indicaciones,
      proyectoUrl: examen.proyectoUrl,
      guiaUrl: examen.guiaUrl,
      notaProfesor: examen.notaProfesor,
      plan: examen.plan,
      periodo: examen.periodo,
      coordinadorCorreo: examen.coordinadorCorreo,
      salonAnterior: examen.salonAnterior,
      requiereProyecto: examen.requiereProyecto,
      requiereCorreo: examen.requiereCorreo,
      cambios: examen.cambios,
    );
  }
}
