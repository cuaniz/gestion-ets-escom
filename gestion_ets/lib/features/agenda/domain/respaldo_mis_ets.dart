import '../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../plan_estudio/data/plan_estudio_local_datasource.dart'
    show planesAJson, planesDesdeJson;
import '../../plan_estudio/domain/plan_estudio.dart';

/// Copia de **Mis ETS** (exámenes elegidos, su seguimiento y sus planes de
/// estudio) para guardarla en la nube y recuperarla en otro teléfono.
class RespaldoMisEts {
  const RespaldoMisEts({
    this.favoritos = const <String>{},
    this.seguimientos = const <String, SeguimientoExamen>{},
    this.planesEstudio = const <String, PlanEstudio>{},
  });

  factory RespaldoMisEts.fromJson(Map<String, dynamic> json) {
    final Object? seg = json['seguimientos'];
    return RespaldoMisEts(
      favoritos: <String>{
        for (final Object? id in (json['favoritos'] as List<Object?>?) ?? const <Object?>[])
          if (id is String) id,
      },
      seguimientos: <String, SeguimientoExamen>{
        if (seg is Map)
          for (final MapEntry<Object?, Object?> e in seg.entries)
            if (e.value is Map)
              e.key.toString(): SeguimientoExamen.fromJson(
                Map<String, dynamic>.from(e.value! as Map),
              ),
      },
      planesEstudio: planesDesdeJson(json['planesEstudio']),
    );
  }

  final Set<String> favoritos;
  final Map<String, SeguimientoExamen> seguimientos;

  /// Planes de estudio (F2.3), id del examen → plan.
  final Map<String, PlanEstudio> planesEstudio;

  bool get estaVacio =>
      favoritos.isEmpty && seguimientos.isEmpty && planesEstudio.isEmpty;

  /// JSON para la nube. La foto del comprobante no se sube: es un archivo
  /// de este teléfono (y puede tener datos personales).
  Map<String, dynamic> toJson() => <String, dynamic>{
        'favoritos': favoritos.toList()..sort(),
        'seguimientos': <String, dynamic>{
          for (final MapEntry<String, SeguimientoExamen> e in seguimientos.entries)
            e.key: e.value.copyWith(comprobanteFotoPath: '').toJson(),
        },
        // Solo si hay: así quien no usa el plan no depende de la regla nueva.
        if (planesEstudio.isNotEmpty) 'planesEstudio': planesAJson(planesEstudio),
      };
}

/// Junta lo del teléfono con lo de la nube **sin borrar nada**: se suman los
/// exámenes de ambos y, si un examen tiene seguimiento en los dos lados, gana
/// el del teléfono (es el más reciente que el alumno ve). Lo mismo con los
/// planes de estudio.
RespaldoMisEts combinarRespaldo(RespaldoMisEts local, RespaldoMisEts nube) =>
    RespaldoMisEts(
      favoritos: <String>{...nube.favoritos, ...local.favoritos},
      seguimientos: <String, SeguimientoExamen>{
        ...nube.seguimientos,
        ...local.seguimientos,
      },
      planesEstudio: <String, PlanEstudio>{
        ...nube.planesEstudio,
        ...local.planesEstudio,
      },
    );

/// Dónde se guarda el respaldo (Firestore, `usuarios/{uid}/respaldo/mis_ets`).
abstract interface class RespaldoRepository {
  /// `null` si todavía no hay respaldo. Lanza un `Failure` si no hay sesión
  /// en la nube o internet.
  Future<RespaldoMisEts?> descargar();

  Future<void> subir(RespaldoMisEts respaldo);
}
