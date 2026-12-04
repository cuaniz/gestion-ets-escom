import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../exams/domain/entities/examen.dart';
import '../../periodos/domain/entities/periodo_ets.dart';
import '../data/historial_repository.dart';

final Provider<HistorialRepository> historialRepositoryProvider =
    Provider<HistorialRepository>((Ref ref) => HistorialFirestoreRepository());

/// Todos los periodos (del más reciente al más antiguo). Lectura pública.
final AutoDisposeFutureProvider<List<PeriodoEts>> periodosHistorialProvider =
    FutureProvider.autoDispose<List<PeriodoEts>>(
  (Ref ref) => ref.watch(periodosRepositoryProvider).listar(),
);

/// Exámenes de un periodo (por su id). Se quedan en memoria mientras la app
/// está abierta: cambiar de periodo y regresar no vuelve a descargar. Jalar
/// para refrescar los descarga otra vez.
final AutoDisposeFutureProviderFamily<List<Examen>, String>
    examenesHistorialProvider =
    FutureProvider.autoDispose.family<List<Examen>, String>(
  (Ref ref, String periodoId) async {
    final List<Examen> examenes =
        await ref.watch(historialRepositoryProvider).examenesDe(periodoId);
    // Solo se guarda si la descarga salió bien (un error se reintenta).
    ref.keepAlive();
    return examenes;
  },
);
