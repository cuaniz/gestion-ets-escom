import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../domain/entities/materia_oficial.dart';
import 'examen_search_provider.dart';

/// Calendario oficial tal como está en la nube, para el panel de
/// administración (con correcciones y materias ocultas).
final AutoDisposeAsyncNotifierProvider<CalendarioAdmin, List<MateriaOficial>>
    calendarioAdminProvider =
    AsyncNotifierProvider.autoDispose<CalendarioAdmin, List<MateriaOficial>>(
  CalendarioAdmin.new,
);

class CalendarioAdmin extends AutoDisposeAsyncNotifier<List<MateriaOficial>> {
  @override
  FutureOr<List<MateriaOficial>> build() =>
      ref.watch(calendarioAdminRepositoryProvider).materiasVigentes();

  /// Guarda la corrección y vuelve a cargar. Lanza el `Failure` si no se
  /// pudo guardar, para que el formulario lo muestre.
  Future<void> guardar(
    MateriaOficial materia, {
    required Map<String, Object?> editado,
    required bool oculto,
  }) async {
    await ref.read(calendarioAdminRepositoryProvider).guardarCorreccion(
          materia.id,
          correcciones: calcularCorrecciones(materia.oficial, editado),
          oculto: oculto,
        );
    // Que el calendario de esta app (SQLite) también se actualice.
    ref
      ..invalidate(sincronizacionExamenesProvider)
      ..invalidateSelf();
  }

  /// Quita todas las correcciones y la vuelve a mostrar.
  Future<void> restaurar(MateriaOficial materia) async {
    await ref.read(calendarioAdminRepositoryProvider).guardarCorreccion(
          materia.id,
          correcciones: const <String, Object?>{},
          oculto: false,
        );
    ref
      ..invalidate(sincronizacionExamenesProvider)
      ..invalidateSelf();
  }
}

/// Filtro de la lista: texto de búsqueda (sin acentos) y si solo se ven las
/// corregidas u ocultas.
List<MateriaOficial> filtrarMaterias(
  List<MateriaOficial> materias, {
  String texto = '',
  bool soloConCambios = false,
}) {
  String normalizar(String t) {
    const String con = 'áéíóúüñ';
    const String sin = 'aeiouun';
    final StringBuffer b = StringBuffer();
    for (final String c in t.toLowerCase().split('')) {
      final int i = con.indexOf(c);
      b.write(i >= 0 ? sin[i] : c);
    }
    return b.toString();
  }

  final String consulta = normalizar(texto.trim());
  return materias
      .where((MateriaOficial m) =>
          (!soloConCambios || m.tieneCorrecciones || m.oculto) &&
          (consulta.isEmpty || normalizar(m.materia).contains(consulta)))
      .toList();
}
