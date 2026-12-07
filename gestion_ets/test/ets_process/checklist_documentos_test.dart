import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/features/auth/presentation/providers/auth_provider.dart';
import 'package:gestion_ets/features/ets_process/presentation/providers/ets_proceso_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Documentos que el alumno palomea en la Guía de ETS.
void main() {
  late ProviderContainer contenedor;

  Future<void> crear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    contenedor = ProviderContainer(
      overrides: <Override>[
        preferenciasProvider.overrideWithValue(prefs),
        idCuentaActivaProvider.overrideWithValue('alumno-1'),
      ],
    );
    addTearDown(contenedor.dispose);
  }

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('reiniciar quita todas las palomitas y lo guarda', () async {
    await crear();
    final ChecklistDocumentosNotifier documentos =
        contenedor.read(checklistDocumentosProvider.notifier);
    await documentos.alternar('credencial');
    await documentos.alternar('ficha-pago');
    expect(contenedor.read(checklistDocumentosProvider).values,
        everyElement(isTrue));

    await documentos.reiniciar();
    expect(contenedor.read(checklistDocumentosProvider), isEmpty);

    // Al volver a abrir la app sigue vacío.
    await crear();
    expect(contenedor.read(checklistDocumentosProvider), isEmpty);
  });
}
