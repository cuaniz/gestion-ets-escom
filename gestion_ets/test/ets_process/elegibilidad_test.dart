import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/features/ets_process/data/guia_repository.dart';
import 'package:gestion_ets/features/ets_process/domain/entities/elegibilidad.dart';
import 'package:gestion_ets/features/ets_process/domain/entities/ets_proceso_models.dart';
import 'package:gestion_ets/features/ets_process/presentation/screens/elegibilidad_admin_screen.dart';
import 'package:gestion_ets/features/ets_process/presentation/widgets/tarjeta_verificador_elegibilidad.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RepoFalso implements GuiaRepository {
  GuiaTramite? publicada;

  @override
  Future<GuiaTramite?> descargar() async => null;

  @override
  Future<void> publicar(GuiaTramite guia) async => publicada = guia;
}

void main() {
  final ReglasElegibilidad reglas = ReglasElegibilidad.porDefecto();

  group('ReglasElegibilidad (reglas de fábrica)', () {
    test('empieza preguntando si reprobó la materia', () {
      expect(reglas.siguientePregunta(const <String, bool>{})?.id, 'reprobo');
      expect(reglas.resultado(const <String, bool>{}), isNull);
    });

    test('si no la reprobó, termina sin hacer más preguntas', () {
      const Map<String, bool> r = <String, bool>{'reprobo': false};
      expect(reglas.siguientePregunta(r), isNull);
      expect(reglas.resultado(r)!.elegible, isFalse);
      expect(reglas.resultado(r)!.titulo, contains('No procede'));
    });

    test('reprobó e inscrito: puede presentar sin preguntar por el dictamen', () {
      const Map<String, bool> r = <String, bool>{'reprobo': true, 'inscrito': true};
      expect(reglas.siguientePregunta(r), isNull);
      final ReglaElegibilidad res = reglas.resultado(r)!;
      expect(res.elegible, isTrue);
      expect(res.documentos, isNot(contains('dictamen')));
      expect(res.documentos, contains('ficha_pago'));
    });

    test('no inscrito: pregunta por el dictamen y lo pide como documento', () {
      const Map<String, bool> r = <String, bool>{'reprobo': true, 'inscrito': false};
      expect(reglas.siguientePregunta(r)?.id, 'dictamen');
      final ReglaElegibilidad con = reglas.resultado(<String, bool>{...r, 'dictamen': true})!;
      expect(con.elegible, isTrue);
      expect(con.documentos, contains('dictamen'));
      expect(reglas.resultado(<String, bool>{...r, 'dictamen': false})!.elegible, isFalse);
    });

    test('los documentos de las reglas existen en la guía', () {
      final Set<String> ids = ChecklistOficialEts.documentos
          .map((DocumentoRequisito d) => d.id)
          .toSet();
      for (final ReglaElegibilidad r in reglas.reglas) {
        expect(ids.containsAll(r.documentos), isTrue, reason: r.titulo);
      }
      expect(reglas.validar(), isNull);
    });
  });

  group('ReglasElegibilidad (reglas del administrador)', () {
    test('si ninguna regla coincide, pide consultar a Gestión Escolar', () {
      const ReglasElegibilidad propias = ReglasElegibilidad(
        preguntas: <PreguntaElegibilidad>[
          PreguntaElegibilidad(id: 'a', texto: '¿A?'),
        ],
        reglas: <ReglaElegibilidad>[
          ReglaElegibilidad(cuando: <String, bool>{'a': true}, elegible: true, titulo: 'Sí'),
        ],
      );
      expect(propias.resultado(const <String, bool>{'a': false}), ReglasElegibilidad.sinRegla);
    });

    test('gana la primera regla que coincide', () {
      const ReglasElegibilidad propias = ReglasElegibilidad(
        preguntas: <PreguntaElegibilidad>[
          PreguntaElegibilidad(id: 'a', texto: '¿A?'),
          PreguntaElegibilidad(id: 'b', texto: '¿B?'),
        ],
        reglas: <ReglaElegibilidad>[
          ReglaElegibilidad(cuando: <String, bool>{'a': true}, elegible: false, titulo: 'Primera'),
          ReglaElegibilidad(
              cuando: <String, bool>{'a': true, 'b': true}, elegible: true, titulo: 'Segunda'),
        ],
      );
      expect(propias.resultado(const <String, bool>{'a': true})!.titulo, 'Primera');
    });

    test('validar detecta reglas sin condiciones o con preguntas que no existen', () {
      const PreguntaElegibilidad p = PreguntaElegibilidad(id: 'a', texto: '¿A?');
      expect(
        const ReglasElegibilidad(preguntas: <PreguntaElegibilidad>[p], reglas: <ReglaElegibilidad>[
          ReglaElegibilidad(cuando: <String, bool>{}, elegible: true, titulo: 'X'),
        ]).validar(),
        contains('condición'),
      );
      expect(
        const ReglasElegibilidad(preguntas: <PreguntaElegibilidad>[p], reglas: <ReglaElegibilidad>[
          ReglaElegibilidad(cuando: <String, bool>{'z': true}, elegible: true, titulo: 'X'),
        ]).validar(),
        contains('ya no existe'),
      );
    });

    test('ida y vuelta por JSON dentro de la guía', () {
      final GuiaTramite guia = GuiaTramite.porDefecto();
      final GuiaTramite leida = GuiaTramite.fromJson(
        jsonDecode(jsonEncode(guia.toJson())) as Map<String, dynamic>,
      );
      expect(leida.elegibilidad.preguntas, reglas.preguntas);
      expect(leida.elegibilidad.reglas.length, reglas.reglas.length);
      expect(leida.elegibilidad.reglas[2].cuando, reglas.reglas[2].cuando);
      expect(leida.elegibilidad.reglas[2].documentos, reglas.reglas[2].documentos);
    });

    test('una guía sin verificador o con uno inválido usa el de fábrica', () {
      expect(GuiaTramite.fromJson(const <String, dynamic>{}).elegibilidad.preguntas,
          reglas.preguntas);
      final GuiaTramite invalida = GuiaTramite.fromJson(<String, dynamic>{
        'elegibilidad': <String, Object?>{
          'preguntas': <Object?>[],
          'reglas': <Object?>[],
        },
      });
      expect(invalida.elegibilidad.reglas.length, reglas.reglas.length);
    });
  });

  group('TarjetaVerificadorElegibilidad', () {
    Future<void> montar(WidgetTester tester, {bool hayTraslapes = false}) =>
        tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TarjetaVerificadorElegibilidad(
                reglas: reglas,
                documentos: ChecklistOficialEts.documentos,
                hayTraslapes: hayTraslapes,
              ),
            ),
          ),
        ));

    testWidgets('recorre las preguntas y muestra los documentos', (WidgetTester tester) async {
      await montar(tester, hayTraslapes: true);
      expect(find.text('¿Cursaste la materia y no la acreditaste?'), findsOneWidget);

      await tester.tap(find.text('Sí'));
      await tester.pump();
      expect(find.text('¿Estás inscrito en el periodo escolar actual?'), findsOneWidget);

      await tester.tap(find.text('No'));
      await tester.pump();
      expect(find.text('¿Tienes un dictamen vigente de la COSIE o del CGC?'), findsOneWidget);

      await tester.tap(find.text('Sí'));
      await tester.pump();
      expect(find.text('Puedes presentar el ETS con tu dictamen'), findsOneWidget);
      expect(find.text('Dictamen vigente (si aplica)'), findsOneWidget);
      expect(find.textContaining('mismo día y turno'), findsOneWidget);

      await tester.tap(find.byTooltip('Empezar de nuevo'));
      await tester.pump();
      expect(find.text('¿Cursaste la materia y no la acreditaste?'), findsOneWidget);
    });

    testWidgets('"Atrás" deshace la última respuesta', (WidgetTester tester) async {
      await montar(tester);
      await tester.tap(find.text('Sí'));
      await tester.pump();
      await tester.tap(find.text('Atrás'));
      await tester.pump();
      expect(find.text('¿Cursaste la materia y no la acreditaste?'), findsOneWidget);
      expect(find.text('Atrás'), findsNothing);
    });

    testWidgets('si no reprobó, no puede presentar', (WidgetTester tester) async {
      await montar(tester);
      await tester.tap(find.text('No'));
      await tester.pump();
      expect(find.text('No procede presentar ETS'), findsOneWidget);
      expect(find.text('Documentos que necesitas'), findsNothing);
    });
  });

  group('ElegibilidadAdminScreen', () {
    testWidgets('quitar una pregunta la quita de las reglas y se publica', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final _RepoFalso repo = _RepoFalso();
      await tester.binding.setSurfaceSize(const Size(800, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          preferenciasProvider.overrideWithValue(prefs),
          guiaRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: ElegibilidadAdminScreen()),
      ));

      // Quitar "dictamen" (tercera pregunta) deja las reglas 3 y 4 iguales a
      // la 2 y la 4 sin la condición; siguen siendo válidas.
      await tester.tap(find.byTooltip('Quitar').at(2));
      await tester.pump();
      await tester.tap(find.text('Publicar cambios'));
      await tester.pumpAndSettle();

      final ReglasElegibilidad publicadas = repo.publicada!.elegibilidad;
      expect(publicadas.preguntas.map((PreguntaElegibilidad p) => p.id),
          <String>['reprobo', 'inscrito']);
      expect(publicadas.reglas.every((ReglaElegibilidad r) => !r.cuando.containsKey('dictamen')),
          isTrue);
      expect(find.text('Verificador publicado para todos'), findsOneWidget);
    });

    testWidgets('no publica si una regla se queda sin condiciones', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final _RepoFalso repo = _RepoFalso();
      await tester.binding.setSurfaceSize(const Size(800, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          preferenciasProvider.overrideWithValue(prefs),
          guiaRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: ElegibilidadAdminScreen()),
      ));

      // Quitar "reprobo" deja la regla 1 sin condiciones.
      await tester.tap(find.byTooltip('Quitar').first);
      await tester.pump();
      await tester.tap(find.text('Publicar cambios'));
      await tester.pumpAndSettle();

      expect(repo.publicada, isNull);
      expect(find.textContaining('necesita al menos una condición'), findsOneWidget);
    });
  });

  group('ReglaElegibilidadFormScreen', () {
    testWidgets('arma la regla con las condiciones y documentos elegidos', (WidgetTester tester) async {
      ReglaElegibilidad? guardada;
      await tester.binding.setSurfaceSize(const Size(800, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () async {
              guardada = await Navigator.of(context).push<ReglaElegibilidad>(
                MaterialPageRoute<ReglaElegibilidad>(
                  builder: (_) => ReglaElegibilidadFormScreen(
                    preguntas: reglas.preguntas,
                    documentos: ChecklistOficialEts.documentos,
                  ),
                ),
              );
            },
            child: const Text('abrir'),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guardar regla'));
      await tester.pump();
      expect(find.text('Escribe el título del resultado'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey<String>('regla-titulo')), 'Caso X');
      await tester.tap(find.descendant(
        of: find.byKey(const ValueKey<String>('condicion-inscrito')),
        matching: find.text('No'),
      ));
      await tester.tap(find.text('Credencial vigente'));
      await tester.pump();
      await tester.tap(find.text('Guardar regla'));
      await tester.pumpAndSettle();

      expect(guardada!.titulo, 'Caso X');
      expect(guardada!.cuando, <String, bool>{'inscrito': false});
      expect(guardada!.documentos, <String>['credencial']);
      expect(guardada!.elegible, isTrue);
    });
  });
}
