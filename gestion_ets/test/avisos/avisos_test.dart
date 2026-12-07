import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/features/avisos/data/avisos_repository_impl.dart';
import 'package:gestion_ets/features/avisos/domain/entities/aviso.dart';
import 'package:gestion_ets/features/avisos/domain/repositories/avisos_repository.dart';
import 'package:gestion_ets/features/avisos/presentation/aviso_form_screen.dart';
import 'package:gestion_ets/features/avisos/presentation/avisos_admin_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

class _RepoFalso implements AvisosRepository {
  List<Aviso> avisos = <Aviso>[];
  Aviso? guardado;
  String? eliminado;

  @override
  Future<List<Aviso>> listar() async => ordenarAvisos(avisos);

  @override
  Future<void> guardar(Aviso aviso) async => guardado = aviso;

  @override
  Future<void> eliminar(String id) async => eliminado = id;
}

Aviso aviso({
  String id = 'a1',
  String titulo = 'Inscripción a ETS',
  DateTime? fecha,
  bool fijado = false,
}) =>
    Aviso(
      id: id,
      titulo: titulo,
      texto: 'Del 5 al 9 de enero en ventanilla.',
      fecha: fecha ?? DateTime(2027, 1, 2),
      fijado: fijado,
    );

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  test('ordenarAvisos: fijados primero y luego el más reciente', () {
    final List<Aviso> orden = ordenarAvisos(<Aviso>[
      aviso(id: 'viejo', fecha: DateTime(2026, 12, 1)),
      aviso(id: 'nuevo', fecha: DateTime(2027, 1, 2)),
      aviso(id: 'fijado', fecha: DateTime(2026, 11, 1), fijado: true),
    ]);
    expect(orden.map((Aviso a) => a.id), <String>['fijado', 'nuevo', 'viejo']);
  });

  test('validarAviso', () {
    expect(validarAviso(aviso()), isNull);
    expect(validarAviso(aviso(titulo: '  ')), 'El aviso necesita un título');
    expect(validarAviso(aviso().copyWith(enlace: 'facebook.com/escom')),
        'El enlace debe empezar con https://');
    expect(
      validarAviso(aviso().copyWith(
        fechasClave: List<FechaClave>.filled(
          11,
          FechaClave(tipo: TipoFechaClave.otra, fecha: DateTime(2027)),
        ),
      )),
      isNotNull,
    );
  });

  test('ida y vuelta con Firestore conserva el aviso', () {
    final Aviso original = aviso(fijado: true).copyWith(
      enlace: 'https://www.facebook.com/escomipnmx',
      fechasClave: <FechaClave>[
        FechaClave(
          tipo: TipoFechaClave.inscripcion,
          fecha: DateTime(2027, 1, 5),
          descripcion: 'Inicio',
        ),
      ],
    );
    final Map<String, Object?> mapa = avisoAMapa(original);
    expect(mapa['fecha'], isA<Timestamp>());
    expect(
      (mapa['fechasClave']! as List<Object?>).single,
      <String, Object?>{'tipo': 'inscripcion', 'descripcion': 'Inicio', 'fecha': '2027-01-05'},
    );
    expect(mapa.keys.toSet(), <String>{
      'titulo', 'texto', 'fecha', 'enlace', 'fijado', 'fechasClave',
    }, reason: 'los mismos campos que permite firestore.rules');

    final Aviso leido = avisoDesdeMapa('a1', Map<String, dynamic>.from(mapa));
    expect(leido.titulo, original.titulo);
    expect(leido.fijado, isTrue);
    expect(leido.fecha, original.fecha);
    expect(leido.fechasClave, original.fechasClave);
  });

  group('pantallas', () {
    late _RepoFalso repo;

    Widget app(Widget hijo) => ProviderScope(
          overrides: <Override>[avisosRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(home: hijo),
        );

    setUp(() => repo = _RepoFalso());

    /// Pantalla alta, para que los formularios quepan sin desplazarse.
    void pantallaAlta(WidgetTester tester) {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('la lista muestra los avisos con el fijado primero',
        (WidgetTester tester) async {
      repo.avisos = <Aviso>[
        aviso(id: 'b', titulo: 'Resultados'),
        aviso(id: 'a', titulo: 'Inscripción', fijado: true, fecha: DateTime(2026)),
      ];
      await tester.pumpWidget(app(const AvisosAdminScreen()));
      await tester.pumpAndSettle();

      final double yFijado = tester.getTopLeft(find.text('Inscripción')).dy;
      final double yOtro = tester.getTopLeft(find.text('Resultados')).dy;
      expect(yFijado, lessThan(yOtro));
      expect(find.byIcon(Icons.push_pin_rounded), findsOneWidget);
    });

    testWidgets('no publica sin título', (WidgetTester tester) async {
      pantallaAlta(tester);
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const AvisoFormScreen()));
      await tester.tap(find.text('Publicar aviso'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe un título'), findsOneWidget);
      expect(repo.guardado, isNull);
    });

    testWidgets('publica un aviso nuevo y fijado', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const AvisoFormScreen()));
      await tester.enterText(
        find.byKey(const ValueKey<String>('campo-titulo')),
        'Inscripción a ETS',
      );
      await tester.tap(find.text('Fijar arriba'));
      await tester.tap(find.text('Publicar aviso'));
      await tester.pumpAndSettle();

      expect(repo.guardado?.titulo, 'Inscripción a ETS');
      expect(repo.guardado?.fijado, isTrue);
      expect(repo.guardado?.esNuevo, isTrue);
    });
  });
}
