import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../ets_process/data/ets_proceso_local_datasource.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../favorites/data/datasources/favoritos_local_datasource.dart';
import '../../../favorites/presentation/providers/favoritos_provider.dart';
import '../../../plan_estudio/data/plan_estudio_local_datasource.dart';
import '../../../plan_estudio/presentation/plan_estudio_provider.dart';
import '../../domain/respaldo_mis_ets.dart';

/// Respaldo de **Mis ETS** en la nube.
///
/// - Al iniciar sesión junta lo del teléfono con lo de la nube (sin borrar
///   nada) y sube el resultado.
/// - Después de cada cambio sube la copia nueva.
/// - Si no hay sesión en la nube o internet, no pasa nada: Mis ETS sigue
///   funcionando solo en el teléfono.
class SincronizadorRespaldo {
  SincronizadorRespaldo(this._ref);

  final Ref _ref;

  SharedPreferences get _prefs => _ref.read(preferenciasProvider);
  RespaldoRepository get _repo => _ref.read(respaldoRepositoryProvider);

  Future<RespaldoMisEts> _leerLocal(String cuentaId) async => RespaldoMisEts(
        favoritos: await FavoritosLocalDataSource(_prefs, cuentaId).obtenerIds(),
        seguimientos: EtsProcesoLocalDataSource(_prefs).leerSeguimientos(cuentaId),
        planesEstudio: PlanEstudioLocalDataSource(_prefs).leerPlanes(cuentaId),
      );

  /// Devuelve `true` si se pudo sincronizar con la nube.
  Future<bool> restaurar(String cuentaId) async {
    try {
      final RespaldoMisEts local = await _leerLocal(cuentaId);
      final RespaldoMisEts? nube = await _repo.descargar();
      final RespaldoMisEts combinado =
          nube == null ? local : combinarRespaldo(local, nube);

      final bool cambiaFavoritos =
          combinado.favoritos.length != local.favoritos.length;
      final bool cambiaSeguimiento =
          combinado.seguimientos.length != local.seguimientos.length;
      if (cambiaFavoritos) {
        await FavoritosLocalDataSource(_prefs, cuentaId).guardarIds(combinado.favoritos);
        _ref.invalidate(favoritosExamenesProvider(cuentaId));
      }
      if (cambiaSeguimiento) {
        await EtsProcesoLocalDataSource(_prefs)
            .guardarSeguimientos(cuentaId, combinado.seguimientos);
        _ref.invalidate(seguimientoEtsProvider);
      }
      if (combinado.planesEstudio.length != local.planesEstudio.length) {
        await PlanEstudioLocalDataSource(_prefs)
            .guardarPlanes(cuentaId, combinado.planesEstudio);
        _ref.invalidate(planesEstudioProvider);
      }
      if (!combinado.estaVacio || nube != null) {
        await _repo.subir(combinado);
      }
      return true;
    } on Object {
      return false;
    }
  }

  /// Sube la copia actual de la cuenta activa (sin esperar ni avisar errores).
  void subirCambios() {
    final String? cuentaId = _ref.read(idCuentaActivaProvider);
    if (cuentaId == null) {
      return;
    }
    unawaited(() async {
      try {
        await _repo.subir(await _leerLocal(cuentaId));
      } on Object {
        // Sin sesión en la nube o sin internet: se sube en el próximo cambio
        // o al volver a abrir la app.
      }
    }());
  }
}

final Provider<SincronizadorRespaldo> respaldoMisEtsProvider =
    Provider<SincronizadorRespaldo>(SincronizadorRespaldo.new);

/// Se ejecuta al abrir la app con una cuenta (y al cambiar de cuenta).
final FutureProvider<bool> restauracionRespaldoProvider =
    FutureProvider<bool>((Ref ref) async {
  final String? cuentaId = ref.watch(idCuentaActivaProvider);
  if (cuentaId == null) {
    return false;
  }
  return ref.read(respaldoMisEtsProvider).restaurar(cuentaId);
});
