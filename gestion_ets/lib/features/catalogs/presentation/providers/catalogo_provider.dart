import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/carrera.dart';
import '../../domain/entities/salon.dart';
import '../../domain/repositories/catalogo_repository.dart';

/// Sincronización de catálogos con el backend. Se ejecuta una sola vez
/// mientras la app está abierta (igual que la de exámenes); las consultas
/// leen siempre la caché local. Devuelve `null` si no hubo conexión.
final FutureProvider<DateTime?> sincronizacionCatalogosProvider =
    FutureProvider<DateTime?>((Ref ref) async {
  try {
    await ref.read(catalogoRepositoryProvider).sincronizar();
    return DateTime.now();
  } on Failure {
    return null;
  }
});

/// Catálogo de Carreras — consultado por el buscador público (filtros) y
/// administrado (alta/edición/baja) desde el panel administrativo.
final AutoDisposeAsyncNotifierProvider<CarrerasCatalogo, List<Carrera>>
    carrerasCatalogoProvider =
    AsyncNotifierProvider.autoDispose<CarrerasCatalogo, List<Carrera>>(
  CarrerasCatalogo.new,
);

class CarrerasCatalogo extends AutoDisposeAsyncNotifier<List<Carrera>> {
  CatalogoRepository get _repositorio => ref.read(catalogoRepositoryProvider);

  @override
  FutureOr<List<Carrera>> build() {
    ref.watch(sincronizacionCatalogosProvider);
    return ref.watch(catalogoRepositoryProvider).obtenerCarreras();
  }

  Future<void> crear(Carrera carrera) =>
      _mutarYRefrescar(() => _repositorio.crearCarrera(carrera));

  Future<void> actualizar(Carrera carrera) =>
      _mutarYRefrescar(() => _repositorio.actualizarCarrera(carrera));

  Future<void> eliminar(String id) =>
      _mutarYRefrescar(() => _repositorio.eliminarCarrera(id));

  Future<void> _mutarYRefrescar(Future<void> Function() operacion) async {
    final AsyncValue<List<Carrera>> anterior = state;
    state = const AsyncValue<List<Carrera>>.loading().copyWithPrevious(anterior);
    try {
      await operacion();
      state = AsyncValue<List<Carrera>>.data(await _repositorio.obtenerCarreras());
    } on Object catch (error, trazado) {
      state = AsyncValue<List<Carrera>>.error(error, trazado).copyWithPrevious(anterior);
    }
  }
}

/// Catálogo de Edificios/Salones — análogo al de Carreras.
final AutoDisposeAsyncNotifierProvider<SalonesCatalogo, List<Salon>>
    salonesCatalogoProvider =
    AsyncNotifierProvider.autoDispose<SalonesCatalogo, List<Salon>>(
  SalonesCatalogo.new,
);

class SalonesCatalogo extends AutoDisposeAsyncNotifier<List<Salon>> {
  CatalogoRepository get _repositorio => ref.read(catalogoRepositoryProvider);

  @override
  FutureOr<List<Salon>> build() {
    ref.watch(sincronizacionCatalogosProvider);
    return ref.watch(catalogoRepositoryProvider).obtenerSalones();
  }

  Future<void> crear(Salon salon) =>
      _mutarYRefrescar(() => _repositorio.crearSalon(salon));

  Future<void> actualizar(Salon salon) =>
      _mutarYRefrescar(() => _repositorio.actualizarSalon(salon));

  Future<void> eliminar(String id) =>
      _mutarYRefrescar(() => _repositorio.eliminarSalon(id));

  Future<void> _mutarYRefrescar(Future<void> Function() operacion) async {
    final AsyncValue<List<Salon>> anterior = state;
    state = const AsyncValue<List<Salon>>.loading().copyWithPrevious(anterior);
    try {
      await operacion();
      state = AsyncValue<List<Salon>>.data(await _repositorio.obtenerSalones());
    } on Object catch (error, trazado) {
      state = AsyncValue<List<Salon>>.error(error, trazado).copyWithPrevious(anterior);
    }
  }
}
