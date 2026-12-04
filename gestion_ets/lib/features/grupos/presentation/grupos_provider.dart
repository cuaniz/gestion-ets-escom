import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../domain/grupo_estudio.dart';

/// Materia (nombre como se muestra) y periodo de los grupos a consultar.
typedef MateriaPeriodo = ({String materia, String periodo});

/// Grupos visibles de una materia en un periodo.
final AutoDisposeAsyncNotifierProviderFamily<GruposMateria, List<GrupoEstudio>,
        MateriaPeriodo> gruposMateriaProvider =
    AsyncNotifierProvider.autoDispose
        .family<GruposMateria, List<GrupoEstudio>, MateriaPeriodo>(
  GruposMateria.new,
);

class GruposMateria
    extends AutoDisposeFamilyAsyncNotifier<List<GrupoEstudio>, MateriaPeriodo> {
  GruposRepository get _repo => ref.read(gruposRepositoryProvider);

  @override
  FutureOr<List<GrupoEstudio>> build(MateriaPeriodo arg) =>
      ref.watch(gruposRepositoryProvider).gruposDe(
            materiaClave: claveMateria(arg.materia),
            periodo: arg.periodo,
          );

  /// Lanza el `Failure` si no se pudo crear (lo muestra el formulario).
  Future<void> crear({
    required String nombre,
    required String descripcion,
    required String enlace,
  }) async {
    await _repo.crear(
      materia: arg.materia,
      periodo: arg.periodo,
      nombre: nombre,
      descripcion: descripcion,
      enlace: enlace,
    );
    ref.invalidateSelf();
    await future;
  }

  /// Une o saca a la cuenta actual. Se ve al instante y, si falla, regresa
  /// al estado anterior y lanza el `Failure`.
  Future<void> alternarMiembro(GrupoEstudio grupo) async {
    final String? uid = _repo.uidActual;
    final List<GrupoEstudio>? anterior = state.valueOrNull;
    if (uid == null || anterior == null) return;
    final List<String> miembros = grupo.tieneMiembro(uid)
        ? (grupo.miembros.toList()..remove(uid))
        : <String>[...grupo.miembros, uid];
    state = AsyncValue<List<GrupoEstudio>>.data(<GrupoEstudio>[
      for (final GrupoEstudio g in anterior)
        g.id == grupo.id ? g.copyWith(miembros: miembros) : g,
    ]);
    try {
      await _repo.alternarMiembro(grupo);
    } on Object {
      state = AsyncValue<List<GrupoEstudio>>.data(anterior);
      rethrow;
    }
  }

  Future<void> reportar(GrupoEstudio grupo) async {
    await _repo.reportar(grupo);
    ref.invalidateSelf();
    await future;
  }

  Future<void> eliminar(GrupoEstudio grupo) async {
    await _repo.eliminar(grupo.id);
    ref.invalidateSelf();
    await future;
  }
}

/// Administrador: grupos con reportes, para moderarlos.
final AutoDisposeAsyncNotifierProvider<GruposReportados, List<GrupoEstudio>>
    gruposReportadosProvider =
    AsyncNotifierProvider.autoDispose<GruposReportados, List<GrupoEstudio>>(
  GruposReportados.new,
);

class GruposReportados extends AutoDisposeAsyncNotifier<List<GrupoEstudio>> {
  @override
  FutureOr<List<GrupoEstudio>> build() =>
      ref.watch(gruposRepositoryProvider).reportados();

  Future<void> moderar(GrupoEstudio grupo, {required bool oculto}) async {
    await ref.read(gruposRepositoryProvider).moderar(grupo.id, oculto: oculto);
    ref.invalidateSelf();
    await future;
  }

  Future<void> eliminar(GrupoEstudio grupo) async {
    await ref.read(gruposRepositoryProvider).eliminar(grupo.id);
    ref.invalidateSelf();
    await future;
  }
}
