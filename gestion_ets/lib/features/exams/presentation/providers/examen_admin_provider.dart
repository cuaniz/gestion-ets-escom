import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../domain/entities/examen.dart';
import 'examen_search_provider.dart';

/// Exámenes guardados en el teléfono (calendario oficial ya sincronizado),
/// para las estadísticas del Panel. Las correcciones del administrador se
/// hacen en la nube con `calendarioAdminProvider`.
final AutoDisposeAsyncNotifierProvider<ExamenesAdmin, List<Examen>>
    examenesAdminProvider =
    AsyncNotifierProvider.autoDispose<ExamenesAdmin, List<Examen>>(
  ExamenesAdmin.new,
);

class ExamenesAdmin extends AutoDisposeAsyncNotifier<List<Examen>> {
  @override
  FutureOr<List<Examen>> build() {
    // Lee la caché local y se recalcula cuando termina la sincronización.
    ref.watch(sincronizacionExamenesProvider);
    return ref.watch(examenRepositoryProvider).obtenerTodos();
  }
}
