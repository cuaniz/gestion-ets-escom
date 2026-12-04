import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/grupos/data/grupos_firestore_repository.dart';
import 'package:gestion_ets/features/grupos/domain/grupo_estudio.dart';
import 'package:gestion_ets/features/grupos/presentation/grupos_estudio_screen.dart';
import 'package:gestion_ets/features/grupos/presentation/grupos_reportados_lista.dart';
import 'package:gestion_ets/features/moderacion/moderacion_screen.dart';
import 'package:gestion_ets/features/tips/domain/tip.dart' show Tip, TipsRepository;
import 'package:intl/date_symbol_data_local.dart';

const String _whatsapp = 'https://chat.whatsapp.com/AbC123';

GrupoEstudio grupo({
  String id = 'g1',
  String materia = 'Cálculo',
  String periodo = '2026-2',
  String nombre = 'Repaso en las tardes',
  String autor = 'otro',
  PlataformaGrupo plataforma = PlataformaGrupo.whatsapp,
  DateTime? creadoEn,
  List<String>? miembros,
  List<String> reportantes = const <String>[],
  bool oculto = false,
  bool revisado = false,
}) =>
    GrupoEstudio(
      id: id,
      materiaClave: claveMateria(materia),
      materia: materia,
      periodo: periodo,
      nombre: nombre,
      plataforma: plataforma,
      autor: autor,
      creadoEn: creadoEn ?? DateTime(2027, 1, 2),
      miembros: miembros ?? <String>[autor],
      reportantes: reportantes,
      oculto: oculto,
      revisado: revisado,
    );

/// Repositorio en memoria que imita lo que hacen las reglas de Firestore.
class _RepoFalso implements GruposRepository {
  _RepoFalso({this.uid});

  final String? uid;
  final Map<String, GrupoEstudio> grupos = <String, GrupoEstudio>{};
  final Map<String, String> enlaces = <String, String>{};
  int _siguiente = 1;

  @override
  String? get uidActual => uid;

  @override
  Future<List<GrupoEstudio>> gruposDe({
    required String materiaClave,
    required String periodo,
  }) async =>
      ordenarGrupos(grupos.values.where((GrupoEstudio g) =>
          g.materiaClave == materiaClave && g.periodo == periodo && !g.oculto));

  @override
  Future<void> crear({
    required String materia,
    required String periodo,
    required String nombre,
    required String descripcion,
    required String enlace,
  }) async {
    final String? error =
        validarGrupo(nombre: nombre, descripcion: descripcion, enlace: enlace);
    if (error != null) throw ValidacionFailure(error);
    final String id = 'nuevo${_siguiente++}';
    grupos[id] = grupo(
      id: id,
      materia: materia,
      periodo: periodo,
      nombre: nombre.trim(),
      autor: uid!,
      plataforma: PlataformaGrupo.deEnlace(enlace)!,
    );
    enlaces[id] = enlace.trim();
  }

  @override
  Future<String> enlace(String grupoId) async {
    if (uid == null) throw const CredencialesFailure('Sin sesión');
    return enlaces[grupoId] ?? _whatsapp;
  }

  @override
  Future<void> alternarMiembro(GrupoEstudio g) async {
    final GrupoEstudio actual = grupos[g.id]!;
    grupos[g.id] = actual.copyWith(
      miembros: actual.tieneMiembro(uid)
          ? (actual.miembros.toList()..remove(uid))
          : <String>[...actual.miembros, uid!],
    );
  }

  @override
  Future<void> reportar(GrupoEstudio g) async {
    final GrupoEstudio actual = grupos[g.id]!;
    grupos[g.id] = actual.copyWith(
      reportantes: <String>[...actual.reportantes, uid!],
      oculto: ocultoTrasReporte(
        ocultoAntes: actual.oculto,
        revisado: actual.revisado,
        reportes: actual.reportes + 1,
      ),
    );
  }

  @override
  Future<void> eliminar(String id) async {
    grupos.remove(id);
    enlaces.remove(id);
  }

  @override
  Future<List<GrupoEstudio>> reportados() async => ordenarGruposParaModerar(
      grupos.values.where((GrupoEstudio g) => g.reportes > 0));

  @override
  Future<void> moderar(String id, {required bool oculto}) async =>
      grupos[id] = grupos[id]!.copyWith(oculto: oculto, revisado: true);
}

/// Tips vacíos, para la pantalla de Reportes.
class _TipsVacios implements TipsRepository {
  @override
  String? get uidActual => 'admin';
  @override
  Future<List<Tip>> reportados() async => <Tip>[];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _abrir(
  WidgetTester tester,
  _RepoFalso repo,
  Widget pantalla,
) async {
  await tester.pumpWidget(ProviderScope(
    overrides: <Override>[
      gruposRepositoryProvider.overrideWithValue(repo),
      tipsRepositoryProvider.overrideWithValue(_TipsVacios()),
    ],
    child: MaterialApp(home: pantalla),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  group('reglas de los grupos', () {
    test('acepta invitaciones de WhatsApp, Telegram y Discord', () {
      expect(PlataformaGrupo.deEnlace(_whatsapp), PlataformaGrupo.whatsapp);
      expect(PlataformaGrupo.deEnlace(' https://t.me/+abc '), PlataformaGrupo.telegram);
      expect(PlataformaGrupo.deEnlace('https://discord.gg/xyz'), PlataformaGrupo.discord);
      expect(PlataformaGrupo.deEnlace('https://discord.com/invite/xyz'), PlataformaGrupo.discord);
      expect(PlataformaGrupo.deEnlace('https://chat.whatsapp.com/'), isNull);
      expect(PlataformaGrupo.deEnlace('http://chat.whatsapp.com/abc'), isNull);
      expect(PlataformaGrupo.deEnlace('https://sitio-raro.com/abc'), isNull);
    });

    test('validarGrupo revisa nombre, descripción y enlace', () {
      expect(validarGrupo(nombre: 'Repaso', descripcion: '', enlace: _whatsapp), isNull);
      expect(validarGrupo(nombre: ' a ', descripcion: '', enlace: _whatsapp), isNotNull);
      expect(
        validarGrupo(nombre: 'Repaso', descripcion: 'x' * 301, enlace: _whatsapp),
        isNotNull,
      );
      expect(validarGrupo(nombre: 'Repaso', descripcion: '', enlace: 'hola'), isNotNull);
      expect(
        validarGrupo(nombre: 'Repaso', descripcion: '', enlace: '$_whatsapp extra'),
        isNotNull,
      );
    });

    test('ordenarGrupos: más integrantes primero y luego el más reciente', () {
      final List<GrupoEstudio> orden = ordenarGrupos(<GrupoEstudio>[
        grupo(id: 'viejo', creadoEn: DateTime(2026)),
        grupo(id: 'grande', miembros: <String>['a', 'b', 'c']),
        grupo(id: 'nuevo', creadoEn: DateTime(2027, 2)),
      ]);
      expect(orden.map((GrupoEstudio g) => g.id), <String>['grande', 'nuevo', 'viejo']);
    });

    test('grupoDesdeMapa lee el documento de Firestore', () {
      final GrupoEstudio g = grupoDesdeMapa('x', <String, dynamic>{
        'materiaClave': 'calculo',
        'materia': 'Cálculo',
        'periodo': '2026-2',
        'nombre': 'Repaso',
        'plataforma': 'discord',
        'autor': 'ana',
        'miembros': <Object?>['ana', 4],
      });
      expect(g.plataforma, PlataformaGrupo.discord);
      expect(g.miembros, <String>['ana']);
      expect(g.descripcion, '');
      expect(g.oculto, isFalse);
      expect(rutaEnlaceGrupo('x'), 'grupos/x/privado/enlace');
    });
  });

  group('GruposEstudioScreen', () {
    testWidgets('un invitado ve los grupos pero no puede unirse ni crear',
        (WidgetTester tester) async {
      final _RepoFalso repo = _RepoFalso()..grupos['g1'] = grupo();
      await _abrir(tester, repo,
          const GruposEstudioScreen(materia: 'Cálculo', periodo: '2026-2'));

      expect(find.text('Repaso en las tardes'), findsOneWidget);
      expect(find.text('Inicia sesión para unirte'), findsOneWidget);
      expect(find.text('Unirme'), findsNothing);
      expect(find.text('Crear grupo'), findsNothing);
    });

    testWidgets('solo muestra los grupos del periodo del examen',
        (WidgetTester tester) async {
      final _RepoFalso repo = _RepoFalso(uid: 'ana')
        ..grupos['g1'] = grupo()
        ..grupos['g2'] = grupo(id: 'g2', periodo: '2026-1', nombre: 'Del periodo pasado');
      await _abrir(tester, repo,
          const GruposEstudioScreen(materia: 'Cálculo', periodo: '2026-2'));

      expect(find.text('Repaso en las tardes'), findsOneWidget);
      expect(find.text('Del periodo pasado'), findsNothing);
    });

    testWidgets('unirse agrega a la cuenta y abre el enlace',
        (WidgetTester tester) async {
      final List<String> abiertos = <String>[];
      final _RepoFalso repo = _RepoFalso(uid: 'ana')..grupos['g1'] = grupo();
      await _abrir(
        tester,
        repo,
        GruposEstudioScreen(
          materia: 'Cálculo',
          periodo: '2026-2',
          abrirEnlace: (String e) async => abiertos.add(e),
        ),
      );

      expect(find.textContaining('1 integrante'), findsOneWidget);
      await tester.tap(find.text('Unirme'));
      await tester.pumpAndSettle();

      expect(abiertos, <String>[_whatsapp]);
      expect(repo.grupos['g1']!.tieneMiembro('ana'), isTrue);
      expect(find.textContaining('2 integrantes'), findsOneWidget);
      expect(find.text('Abrir en WhatsApp'), findsOneWidget);

      await tester.tap(find.text('Ya no estoy'));
      await tester.pumpAndSettle();
      expect(repo.grupos['g1']!.tieneMiembro('ana'), isFalse);
    });

    testWidgets('crear un grupo pide un enlace válido',
        (WidgetTester tester) async {
      final _RepoFalso repo = _RepoFalso(uid: 'ana');
      await _abrir(tester, repo,
          const GruposEstudioScreen(materia: 'Cálculo', periodo: '2026-2'));

      await tester.tap(find.text('Crear grupo'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('grupo-nombre')), 'Estudio nocturno');
      await tester.enterText(find.byKey(const Key('grupo-enlace')), 'https://mi-pagina.com');
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pega la invitación de WhatsApp (chat'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('grupo-enlace')), 'https://t.me/+estudio');
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();

      expect(find.text('Estudio nocturno'), findsOneWidget);
      expect(find.textContaining('Telegram'), findsWidgets);
      expect(find.textContaining('Lo creaste tú'), findsOneWidget);
      expect(repo.grupos.values.single.periodo, '2026-2');
    });

    testWidgets('el tercer reporte oculta el grupo', (WidgetTester tester) async {
      final _RepoFalso repo = _RepoFalso(uid: 'ana')
        ..grupos['g1'] = grupo(reportantes: <String>['b', 'c']);
      await _abrir(tester, repo,
          const GruposEstudioScreen(materia: 'Cálculo', periodo: '2026-2'));

      await tester.tap(find.byTooltip('Más opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reportar').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Reportar'));
      await tester.pumpAndSettle();

      expect(repo.grupos['g1']!.oculto, isTrue);
      expect(find.text('Repaso en las tardes'), findsNothing);
    });
  });

  testWidgets('moderación: ver el enlace y volver a mostrar un grupo',
      (WidgetTester tester) async {
    final _RepoFalso repo = _RepoFalso(uid: 'admin')
      ..grupos['g1'] = grupo(reportantes: <String>['a', 'b', 'c'], oculto: true)
      ..enlaces['g1'] = 'https://discord.gg/sospechoso';
    await _abrir(tester, repo, const Scaffold(body: GruposReportadosLista()));

    expect(find.text('Oculto por reportes · sin revisar'), findsOneWidget);
    await tester.tap(find.text('Ver enlace'));
    await tester.pumpAndSettle();
    expect(find.text('https://discord.gg/sospechoso'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();
    expect(repo.grupos['g1']!.oculto, isFalse);
    expect(find.text('Visible · revisado'), findsOneWidget);
  });

  testWidgets('Reportes tiene pestañas de tips y de grupos',
      (WidgetTester tester) async {
    final _RepoFalso repo = _RepoFalso(uid: 'admin')
      ..grupos['g1'] = grupo(reportantes: <String>['a']);
    await _abrir(tester, repo, const ModeracionScreen());

    expect(find.text('No hay tips reportados.'), findsOneWidget);
    await tester.tap(find.text('Grupos'));
    await tester.pumpAndSettle();
    expect(find.text('Repaso en las tardes'), findsOneWidget);
  });
}
