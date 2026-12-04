import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/bitacora/data/bitacora_repository_impl.dart';
import 'package:gestion_ets/features/bitacora/domain/registro_bitacora.dart';
import 'package:gestion_ets/features/bitacora/presentation/bitacora_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

class _RepoFalso implements BitacoraRepository {
  _RepoFalso(this.respuesta);

  final Object respuesta;

  @override
  Future<List<RegistroBitacora>> recientes({int limite = 30}) async {
    final Object r = respuesta;
    if (r is Failure) {
      throw r;
    }
    return r as List<RegistroBitacora>;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  test('lee el registro que escribe el scraper', () {
    final RegistroBitacora r = registroDesdeMapa('2026-12-04T00-58-30', <String, dynamic>{
      'fecha': Timestamp.fromDate(DateTime.utc(2026, 12, 4, 0, 58, 30)),
      'origen': 'manual',
      'resultado': 'conCambios',
      'periodoId': '2026-2-especial',
      'materiasLeidas': 173,
      'nuevas': 173,
      'modificadas': 0,
      'retiradas': 0,
      'detalleModificadas': <Object?>[],
      'advertencias': <Object?>['fecha no reconocida'],
      'error': '',
      'duracionMs': 4210,
    });
    expect(r.resultado, ResultadoScraper.conCambios);
    expect(r.materiasLeidas, 173);
    expect(r.advertencias, <String>['fecha no reconocida']);
    expect(r.duracion, const Duration(milliseconds: 4210));
    expect(r.resumen, '173 materias · 173 nuevas');
  });

  test('el resumen de un error es el mensaje', () {
    final RegistroBitacora r = RegistroBitacora(
      id: 'x',
      fecha: DateTime(2026),
      resultado: ResultadoScraper.desdeNombre('error'),
      error: 'FormatoNoReconocido: …',
    );
    expect(r.fallo, isTrue);
    expect(r.resumen, 'FormatoNoReconocido: …');
  });

  Widget app(BitacoraRepository repo, Widget hijo) => ProviderScope(
        overrides: <Override>[bitacoraRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(home: Scaffold(body: hijo)),
      );

  testWidgets('la tarjeta del Panel muestra la última ejecución',
      (WidgetTester tester) async {
    await tester.pumpWidget(app(
      _RepoFalso(<RegistroBitacora>[
        RegistroBitacora(
          id: 'b',
          fecha: DateTime(2026, 12, 4, 10),
          resultado: ResultadoScraper.error,
          error: 'La página respondió 503',
        ),
        RegistroBitacora(
          id: 'a',
          fecha: DateTime(2026, 12, 4, 8),
          resultado: ResultadoScraper.sinCambios,
          materiasLeidas: 173,
        ),
      ]),
      const TarjetaUltimoScraper(),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('La página respondió 503'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
  });

  testWidgets('si un alumno no tiene permiso, lo dice', (WidgetTester tester) async {
    await tester.pumpWidget(app(
      _RepoFalso(const ServerFailure('No tienes permiso para esta acción')),
      const TarjetaUltimoScraper(),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('No tienes permiso'), findsOneWidget);
  });
}
