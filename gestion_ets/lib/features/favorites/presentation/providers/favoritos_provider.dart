import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../agenda/presentation/providers/respaldo_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/favoritos_local_datasource.dart';
import '../../data/repositories/favoritos_repository_impl.dart';
import '../../domain/repositories/favoritos_repository.dart';
import '../../domain/usecases/alternar_favorito_usecase.dart';
import '../../domain/usecases/limpiar_favoritos_usecase.dart';

final favoritosExamenesProvider = AsyncNotifierProvider.autoDispose
    .family<FavoritosExamenes, Set<String>, String?>(
  FavoritosExamenes.new,
);

final favoritosCuentaActivaProvider = Provider(
  (ref) => favoritosExamenesProvider(ref.watch(idCuentaActivaProvider)),
);

/// Conjunto de identificadores de **exámenes favoritos/guardados**,
/// persistido con `shared_preferences` (caché local offline-first).
///
/// Se expone como `Set<String>` para que cualquier tarjeta de examen pueda
/// preguntar `favoritos.contains(examen.id)` sin recorrer listas.
class FavoritosExamenes
    extends AutoDisposeFamilyAsyncNotifier<Set<String>, String?> {
  FavoritosRepository _repositorio(String cuentaId) => FavoritosRepositoryImpl(
      FavoritosLocalDataSource(ref.read(preferenciasProvider), cuentaId));

  @override
  FutureOr<Set<String>> build(String? cuentaId) =>
      cuentaId == null ? const <String>{} : _repositorio(cuentaId).obtenerIds();

  Future<void> alternar(String examenId) async {
    final String? id = arg;
    if (id == null) return;
    final AlternarFavoritoUseCase alternar =
        AlternarFavoritoUseCase(_repositorio(id));
    await _guardarCambios(() => alternar.ejecutar(examenId));
  }

  /// Vacía por completo el calendario del alumno (quita todos los ETS).
  Future<void> limpiar() async {
    final String? id = arg;
    if (id == null) return;
    final LimpiarFavoritosUseCase limpiar =
        LimpiarFavoritosUseCase(_repositorio(id));
    await _guardarCambios(limpiar.ejecutar);
  }

  Future<void> _guardarCambios(Future<Set<String>> Function() guardar) async {
    final KeepAliveLink link = ref.keepAlive();
    final AsyncValue<Set<String>> anterior = state;
    state = const AsyncValue<Set<String>>.loading().copyWithPrevious(anterior);
    try {
      state = await AsyncValue.guard(guardar);
      if (!state.hasError) {
        ref.read(respaldoMisEtsProvider).subirCambios();
      }
    } finally {
      link.close();
    }
  }
}
