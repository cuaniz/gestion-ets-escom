import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../domain/entities/aviso.dart';

/// Avisos para el panel de administración.
final AutoDisposeAsyncNotifierProvider<AvisosAdmin, List<Aviso>>
    avisosAdminProvider =
    AsyncNotifierProvider.autoDispose<AvisosAdmin, List<Aviso>>(
  AvisosAdmin.new,
);

class AvisosAdmin extends AutoDisposeAsyncNotifier<List<Aviso>> {
  @override
  FutureOr<List<Aviso>> build() => ref.watch(avisosRepositoryProvider).listar();

  /// Lanza el `Failure` si no se pudo guardar (lo muestra el formulario).
  Future<void> guardar(Aviso aviso) async {
    await ref.read(avisosRepositoryProvider).guardar(aviso);
    ref.invalidateSelf();
  }

  Future<void> eliminar(String id) async {
    await ref.read(avisosRepositoryProvider).eliminar(id);
    ref.invalidateSelf();
  }
}
