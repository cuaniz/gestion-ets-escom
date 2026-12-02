import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';
import 'examen_search_provider.dart';

/// `Notifier` que respalda el **CRUD completo de la oferta de exámenes**
/// del Módulo Administrativo (Altas, Bajas, Cambios y Consultas).
///
/// Cada operación de escritura reconstruye la lista a partir del repositorio
/// para que la tabla administrativa, el buscador público y el dashboard
/// permanezcan consistentes entre sí.
final AutoDisposeAsyncNotifierProvider<ExamenesAdmin, List<Examen>>
    examenesAdminProvider =
    AsyncNotifierProvider.autoDispose<ExamenesAdmin, List<Examen>>(
  ExamenesAdmin.new,
);

class ExamenesAdmin extends AutoDisposeAsyncNotifier<List<Examen>> {
  ExamenRepository get _repositorio => ref.read(examenRepositoryProvider);

  @override
  FutureOr<List<Examen>> build() {
    // Lee la caché local y se recalcula cuando termina la sincronización.
    ref.watch(sincronizacionExamenesProvider);
    return ref.watch(examenRepositoryProvider).obtenerTodos();
  }

  Future<void> crear(Examen examen) => _ejecutarYRefrescar(() => _repositorio.crear(examen));

  Future<void> actualizar(Examen examen) =>
      _ejecutarYRefrescar(() => _repositorio.actualizar(examen));

  Future<void> eliminar(String id) =>
      _ejecutarYRefrescar(() => _repositorio.eliminar(id));

  /// Ejecuta una mutación conservando la lista anterior visible mientras
  /// se procesa y, si falla, también al mostrar el error — así la tabla no
  /// desaparece y la UI puede notificar el problema con un Snackbar sin
  /// perder el contenido ya cargado (`AsyncValue.copyWithPrevious`).
  Future<void> _ejecutarYRefrescar(Future<void> Function() operacion) async {
    final AsyncValue<List<Examen>> anterior = state;
    state = const AsyncValue<List<Examen>>.loading().copyWithPrevious(anterior);
    try {
      await operacion();
      state = AsyncValue<List<Examen>>.data(await _repositorio.obtenerTodos());
    } on Object catch (error, trazado) {
      state = AsyncValue<List<Examen>>.error(error, trazado).copyWithPrevious(anterior);
    }
  }
}
