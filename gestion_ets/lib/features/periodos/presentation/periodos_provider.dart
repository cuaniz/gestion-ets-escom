import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../domain/entities/periodo_ets.dart';

/// Periodos de ETS para el panel de administración.
final AutoDisposeAsyncNotifierProvider<PeriodosAdmin, List<PeriodoEts>>
    periodosAdminProvider =
    AsyncNotifierProvider.autoDispose<PeriodosAdmin, List<PeriodoEts>>(
  PeriodosAdmin.new,
);

class PeriodosAdmin extends AutoDisposeAsyncNotifier<List<PeriodoEts>> {
  @override
  FutureOr<List<PeriodoEts>> build() =>
      ref.watch(periodosRepositoryProvider).listar();

  /// Lanza el `Failure` si no se pudo guardar (lo muestra el formulario).
  Future<void> guardar(PeriodoEts periodo) async {
    await ref.read(periodosRepositoryProvider).guardar(periodo);
    ref.invalidateSelf();
  }

  Future<void> eliminar(PeriodoEts periodo) async {
    await ref.read(periodosRepositoryProvider).eliminar(periodo);
    ref.invalidateSelf();
  }
}
