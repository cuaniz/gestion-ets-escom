import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../domain/tip.dart';

/// Tips visibles de una materia. La llave es el **nombre** de la materia
/// (como se muestra); por dentro se busca con [claveMateria].
final AutoDisposeAsyncNotifierProviderFamily<TipsMateria, List<Tip>, String>
    tipsMateriaProvider =
    AsyncNotifierProvider.autoDispose.family<TipsMateria, List<Tip>, String>(
  TipsMateria.new,
);

class TipsMateria extends AutoDisposeFamilyAsyncNotifier<List<Tip>, String> {
  TipsRepository get _repo => ref.read(tipsRepositoryProvider);

  @override
  FutureOr<List<Tip>> build(String materia) =>
      ref.watch(tipsRepositoryProvider).tipsDeMateria(claveMateria(materia));

  /// Lanza el `Failure` si no se pudo publicar (lo muestra el diálogo).
  Future<void> publicar(String texto) async {
    await _repo.publicar(materia: arg, texto: texto);
    ref.invalidateSelf();
    await future;
  }

  /// Marca o desmarca "útil". Se ve el cambio al instante y, si falla, se
  /// regresa al estado anterior y se lanza el `Failure`.
  Future<void> alternarUtil(Tip tip) async {
    final String? uid = _repo.uidActual;
    final List<Tip>? anterior = state.valueOrNull;
    if (uid == null || anterior == null) return;
    final List<String> votantes = tip.votadoPor(uid)
        ? (tip.votantes.toList()..remove(uid))
        : <String>[...tip.votantes, uid];
    state = AsyncValue<List<Tip>>.data(<Tip>[
      for (final Tip t in anterior)
        t.id == tip.id ? t.copyWith(votantes: votantes) : t,
    ]);
    try {
      await _repo.alternarUtil(tip);
    } on Object {
      state = AsyncValue<List<Tip>>.data(anterior);
      rethrow;
    }
  }

  Future<void> reportar(Tip tip) async {
    await _repo.reportar(tip);
    ref.invalidateSelf();
    await future;
  }

  Future<void> eliminar(Tip tip) async {
    await _repo.eliminar(tip.id);
    ref.invalidateSelf();
    await future;
  }
}

/// Administrador: tips con reportes, para moderarlos.
final AutoDisposeAsyncNotifierProvider<TipsReportados, List<Tip>>
    tipsReportadosProvider =
    AsyncNotifierProvider.autoDispose<TipsReportados, List<Tip>>(
  TipsReportados.new,
);

class TipsReportados extends AutoDisposeAsyncNotifier<List<Tip>> {
  @override
  FutureOr<List<Tip>> build() => ref.watch(tipsRepositoryProvider).reportados();

  Future<void> moderar(Tip tip, {required bool oculto}) async {
    await ref.read(tipsRepositoryProvider).moderar(tip.id, oculto: oculto);
    ref.invalidateSelf();
    await future;
  }

  Future<void> eliminar(Tip tip) async {
    await ref.read(tipsRepositoryProvider).eliminar(tip.id);
    ref.invalidateSelf();
    await future;
  }
}
