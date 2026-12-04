import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/tips/data/tips_firestore_repository.dart';
import 'package:gestion_ets/features/tips/domain/tip.dart';
import 'package:gestion_ets/features/tips/presentation/tips_materia_screen.dart';
import 'package:gestion_ets/features/tips/presentation/tips_reportados_lista.dart';
import 'package:intl/date_symbol_data_local.dart';

Tip tip({
  String id = 't1',
  String materia = 'Cálculo',
  String texto = 'Practica los ejercicios de la guía.',
  String autor = 'otro',
  DateTime? creadoEn,
  List<String> votantes = const <String>[],
  List<String> reportantes = const <String>[],
  bool oculto = false,
  bool revisado = false,
}) =>
    Tip(
      id: id,
      materiaClave: claveMateria(materia),
      materia: materia,
      texto: texto,
      autor: autor,
      creadoEn: creadoEn ?? DateTime(2027, 1, 2),
      votantes: votantes,
      reportantes: reportantes,
      oculto: oculto,
      revisado: revisado,
    );

/// Repositorio en memoria que imita lo que hacen las reglas de Firestore.
class _RepoFalso implements TipsRepository {
  _RepoFalso({this.uid});

  final String? uid;
  final Map<String, Tip> tips = <String, Tip>{};
  int _siguiente = 1;

  @override
  String? get uidActual => uid;

  @override
  Future<List<Tip>> tipsDeMateria(String materiaClave) async => ordenarTips(
        tips.values.where((Tip t) => t.materiaClave == materiaClave && !t.oculto),
      );

  @override
  Future<void> publicar({required String materia, required String texto}) async {
    final String? error = validarTextoTip(texto);
    if (error != null) throw ValidacionFailure(error);
    final String id = 'nuevo${_siguiente++}';
    tips[id] = tip(id: id, materia: materia, texto: texto.trim(), autor: uid!);
  }

  @override
  Future<void> alternarUtil(Tip t) async {
    final Tip actual = tips[t.id]!;
    tips[t.id] = actual.copyWith(
      votantes: actual.votadoPor(uid)
          ? (actual.votantes.toList()..remove(uid))
          : <String>[...actual.votantes, uid!],
    );
  }

  @override
  Future<void> reportar(Tip t) async {
    final Tip actual = tips[t.id]!;
    final int reportes = actual.reportes + 1;
    tips[t.id] = actual.copyWith(
      reportantes: <String>[...actual.reportantes, uid!],
      oculto: ocultoTrasReporte(
        ocultoAntes: actual.oculto,
        revisado: actual.revisado,
        reportes: reportes,
      ),
    );
  }

  @override
  Future<void> eliminar(String id) async => tips.remove(id);

  @override
  Future<List<Tip>> reportados() async =>
      ordenarParaModerar(tips.values.where((Tip t) => t.reportes > 0));

  @override
  Future<void> moderar(String id, {required bool oculto}) async =>
      tips[id] = tips[id]!.copyWith(oculto: oculto, revisado: true);
}

Future<void> _abrir(WidgetTester tester, _RepoFalso repo, Widget pantalla) async {
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[tipsRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(home: pantalla),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  group('reglas de los tips', () {
    test('claveMateria ignora acentos, mayúsculas y espacios de más', () {
      expect(claveMateria('  Cálculo   Aplicado '), 'calculo aplicado');
      expect(claveMateria('CALCULO APLICADO'), claveMateria('Cálculo aplicado'));
      expect(claveMateria('Diseño de Sistemas'), 'diseno de sistemas');
    });

    test('validarTextoTip pide entre 10 y 1000 caracteres', () {
      expect(validarTextoTip('  corto  '), isNotNull);
      expect(validarTextoTip('Estudia la guía completa'), isNull);
      expect(validarTextoTip('a' * (largoMaximoTip + 1)), isNotNull);
    });

    test('se oculta al llegar a 3 reportes, salvo si ya se revisó', () {
      expect(ocultoTrasReporte(ocultoAntes: false, revisado: false, reportes: 2), isFalse);
      expect(ocultoTrasReporte(ocultoAntes: false, revisado: false, reportes: 3), isTrue);
      expect(ocultoTrasReporte(ocultoAntes: false, revisado: true, reportes: 5), isFalse);
      expect(ocultoTrasReporte(ocultoAntes: true, revisado: true, reportes: 1), isTrue);
    });

    test('ordenarTips: más útiles primero y, si empatan, el más reciente', () {
      final List<Tip> orden = ordenarTips(<Tip>[
        tip(id: 'viejo', creadoEn: DateTime(2026, 1, 1)),
        tip(id: 'util', votantes: <String>['a', 'b'], creadoEn: DateTime(2025)),
        tip(id: 'nuevo', creadoEn: DateTime(2027, 1, 1)),
      ]);
      expect(orden.map((Tip t) => t.id), <String>['util', 'nuevo', 'viejo']);
    });

    test('ordenarParaModerar: ocultos sin revisar primero, luego por reportes', () {
      final List<Tip> orden = ordenarParaModerar(<Tip>[
        tip(id: 'uno', reportantes: <String>['a']),
        tip(id: 'dos', reportantes: <String>['a', 'b']),
        tip(id: 'oculto', reportantes: <String>['a', 'b', 'c'], oculto: true),
        tip(id: 'revisado', reportantes: <String>['a', 'b', 'c', 'd'], oculto: true, revisado: true),
      ]);
      expect(orden.map((Tip t) => t.id), <String>['oculto', 'revisado', 'dos', 'uno']);
    });

    test('tipDesdeMapa lee el documento de Firestore', () {
      final Tip t = tipDesdeMapa('x', <String, dynamic>{
        'materiaClave': 'calculo',
        'materia': 'Cálculo',
        'texto': 'Repasa límites',
        'autor': 'ana',
        'votantes': <Object?>['beto', 3],
        'reportantes': null,
        'oculto': true,
      });
      expect(t.votantes, <String>['beto']);
      expect(t.reportantes, isEmpty);
      expect(t.oculto, isTrue);
      expect(t.revisado, isFalse);
    });
  });

  group('TipsMateriaScreen', () {
    testWidgets('un invitado lee los tips pero no puede escribir ni votar',
        (WidgetTester tester) async {
      final _RepoFalso repo = _RepoFalso()..tips['t1'] = tip();
      await _abrir(tester, repo, const TipsMateriaScreen(materia: 'Cálculo'));

      expect(find.text('Practica los ejercicios de la guía.'), findsOneWidget);
      expect(find.text('Inicia sesión para participar'), findsOneWidget);
      expect(find.text('Escribir tip'), findsNothing);
      await tester.tap(find.text('Útil (0)'));
      await tester.pump();
      expect(repo.tips['t1']!.utiles, 0);
    });

    testWidgets('con sesión se publica un tip y se marca otro como útil',
        (WidgetTester tester) async {
      final _RepoFalso repo = _RepoFalso(uid: 'ana')..tips['t1'] = tip();
      await _abrir(tester, repo, const TipsMateriaScreen(materia: 'Cálculo'));

      await tester.tap(find.text('Útil (0)'));
      await tester.pumpAndSettle();
      expect(find.text('Útil (1)'), findsOneWidget);
      expect(repo.tips['t1']!.votadoPor('ana'), isTrue);

      await tester.tap(find.text('Escribir tip'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'corto');
      await tester.tap(find.text('Publicar'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe al menos 10 caracteres'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'El profe pregunta mucho de series.');
      await tester.tap(find.text('Publicar'));
      await tester.pumpAndSettle();
      expect(find.text('El profe pregunta mucho de series.'), findsOneWidget);
      expect(find.textContaining('Tú ·'), findsOneWidget);
    });

    testWidgets('el tercer reporte oculta el tip', (WidgetTester tester) async {
      final _RepoFalso repo = _RepoFalso(uid: 'ana')
        ..tips['t1'] = tip(reportantes: <String>['b', 'c']);
      await _abrir(tester, repo, const TipsMateriaScreen(materia: 'Cálculo'));

      await tester.tap(find.byTooltip('Más opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reportar').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reportar'));
      await tester.pumpAndSettle();

      expect(repo.tips['t1']!.oculto, isTrue);
      expect(find.text('Practica los ejercicios de la guía.'), findsNothing);
    });

    testWidgets('el autor puede borrar su tip', (WidgetTester tester) async {
      final _RepoFalso repo = _RepoFalso(uid: 'ana')..tips['t1'] = tip(autor: 'ana');
      await _abrir(tester, repo, const TipsMateriaScreen(materia: 'Cálculo'));

      await tester.tap(find.byTooltip('Más opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrar mi tip'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Borrar'));
      await tester.pumpAndSettle();

      expect(repo.tips, isEmpty);
    });
  });

  testWidgets('moderación: el administrador vuelve a mostrar un tip oculto',
      (WidgetTester tester) async {
    final _RepoFalso repo = _RepoFalso(uid: 'admin')
      ..tips['t1'] = tip(reportantes: <String>['a', 'b', 'c'], oculto: true)
      ..tips['t2'] = tip(id: 't2', texto: 'Sin reportes, no aparece.');
    await _abrir(tester, repo, const Scaffold(body: TipsReportadosLista()));

    expect(find.text('Oculto por reportes · sin revisar'), findsOneWidget);
    expect(find.text('Sin reportes, no aparece.'), findsNothing);

    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();

    expect(repo.tips['t1']!.oculto, isFalse);
    expect(repo.tips['t1']!.revisado, isTrue);
    expect(find.text('Visible · revisado'), findsOneWidget);
  });
}
