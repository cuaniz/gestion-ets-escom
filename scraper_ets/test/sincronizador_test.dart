import 'dart:io';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:scraper_ets/scraper_ets.dart';
import 'package:test/test.dart';

/// Almacén en memoria que imita a Firestore (incluido `soloEstosCampos`).
class AlmacenEnMemoria implements AlmacenCalendario {
  final Map<String, Map<String, Map<String, Object?>>> colecciones =
      <String, Map<String, Map<String, Object?>>>{};

  /// Cuántas escrituras se han hecho por colección.
  final Map<String, int> escrituras = <String, int>{};

  /// Si no es null, `escribir` falla para esta colección.
  String? fallarAlEscribir;

  Map<String, Map<String, Object?>> coleccion(String nombre) =>
      colecciones.putIfAbsent(nombre, () => <String, Map<String, Object?>>{});

  @override
  Future<Map<String, Map<String, Object?>>> consultar(
    String coleccion,
    String campo,
    Object valor,
  ) async =>
      <String, Map<String, Object?>>{
        for (final MapEntry<String, Map<String, Object?>> d
            in this.coleccion(coleccion).entries)
          if (d.value[campo] == valor) d.key: Map<String, Object?>.of(d.value),
      };

  @override
  Future<void> escribir(List<Escritura> lista) async {
    if (lista.any((Escritura e) => e.coleccion == fallarAlEscribir)) {
      throw const ErrorFirestore(503, 'Firestore no disponible');
    }
    for (final Escritura e in lista) {
      escrituras.update(e.coleccion, (int n) => n + 1, ifAbsent: () => 1);
      final Map<String, Map<String, Object?>> c = coleccion(e.coleccion);
      c[e.id] = e.soloEstosCampos
          ? <String, Object?>{...?c[e.id], ...e.datos}
          : Map<String, Object?>.of(e.datos);
    }
  }
}

final String paginaMuestra =
    File('test/fixtures/calendario_ets_muestra.html').readAsStringSync();

/// La página de muestra modificada: solo las primeras [materias] materias,
/// con otro encabezado y con reemplazos de texto.
String pagina({
  int? materias,
  String? titulo,
  Map<String, String> reemplazos = const <String, String>{},
}) {
  final Document doc = html_parser.parse(paginaMuestra);
  if (materias != null) {
    doc.querySelectorAll('ul.collapsible > li').skip(materias).forEach(
          (Element li) => li.remove(),
        );
  }
  if (titulo != null) {
    doc.querySelector('h2')!.text = titulo;
  }
  String html = doc.outerHtml;
  reemplazos.forEach((String de, String a) => html = html.replaceAll(de, a));
  return html;
}

void main() {
  late AlmacenEnMemoria almacen;
  late DateTime ahora;
  late String html;

  Sincronizador sincronizador({Future<String> Function()? descargar}) =>
      Sincronizador(
        almacen: almacen,
        descargarPagina: descargar ?? () async => html,
        reloj: () => ahora,
      );

  Map<String, Map<String, Object?>> examenes() =>
      almacen.coleccion(coleccionExamenes);
  Map<String, Map<String, Object?>> bitacora() =>
      almacen.coleccion(coleccionBitacora);

  setUp(() {
    almacen = AlmacenEnMemoria();
    ahora = DateTime.utc(2026, 8, 1, 12);
    html = paginaMuestra;
  });

  test('la primera ejecución guarda el periodo, los exámenes y la bitácora',
      () async {
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.resultado, ResultadoEjecucion.conCambios);
    expect(r.periodoId, '2026-2-especial');
    expect(r.nuevas, hasLength(9));
    expect(examenes(), hasLength(9));

    final Map<String, Object?> so =
        examenes()['2026-2-especial__sistemas-operativos-isc-2020']!;
    expect(so['materia'], 'SISTEMAS OPERATIVOS');
    expect(so['salon'], '2105/LS2');
    expect(so['salonAnterior'], '4113');
    expect(so['periodoId'], '2026-2-especial');
    expect(so['enPagina'], isTrue);
    expect(so['vistaPorPrimeraVez'], ahora);

    final Map<String, Object?> periodo =
        almacen.coleccion(coleccionPeriodos)['2026-2-especial']!;
    expect(periodo['vigente'], isTrue);
    expect(periodo['tipoPeriodo'], 'especial');
    expect(periodo['totalMaterias'], 9);
    expect(periodo['ultimaRevision'], ahora);
    expect(periodo['primerExamen'], isA<String>());

    expect(bitacora(), hasLength(1));
    final Map<String, Object?> registro = bitacora().values.single;
    expect(registro['resultado'], 'conCambios');
    expect(registro['materiasLeidas'], 9);
    expect(registro['nuevas'], 9);
    expect(registro['error'], '');
    expect(bitacora().keys.single, '2026-08-01T12-00-00');
  });

  test('si la página no cambió no reescribe los exámenes', () async {
    await sincronizador().ejecutar();
    ahora = ahora.add(const Duration(hours: 3));
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.resultado, ResultadoEjecucion.sinCambios);
    expect(almacen.escrituras[coleccionExamenes], 9); // solo las primeras
    expect(
      almacen
          .coleccion(coleccionPeriodos)['2026-2-especial']!['ultimaRevision'],
      ahora,
    );
    expect(bitacora(), hasLength(2));
  });

  test(
      'un cambio de salón actualiza solo los campos oficiales y conserva '
      'las correcciones del administrador', () async {
    await sincronizador().ejecutar();
    const String id = '2026-2-especial__sistemas-operativos-isc-2020';
    examenes()[id]!['correcciones'] = <String, Object?>{'salon': '2106'};

    html = pagina(reemplazos: <String, String>{'2105/LS2': '1105'});
    ahora = ahora.add(const Duration(hours: 3));
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.resultado, ResultadoEjecucion.conCambios);
    expect(r.modificadas, hasLength(1));
    expect(r.modificadas.single, contains('salon'));
    expect(examenes()[id]!['salon'], '1105');
    expect(examenes()[id]!['actualizadoEn'], ahora);
    expect(examenes()[id]!['correcciones'], <String, Object?>{'salon': '2106'});
    expect(bitacora().values.last['modificadas'], 1);
  });

  test('una materia que desaparece se marca, no se borra', () async {
    await sincronizador().ejecutar();
    html = pagina(materias: 8);
    ahora = ahora.add(const Duration(hours: 3));
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.retiradas, hasLength(1));
    expect(examenes(), hasLength(9));
    expect(
      examenes()
          .values
          .where((Map<String, Object?> e) => e['enPagina'] == false),
      hasLength(1),
    );
    expect(
      almacen.coleccion(coleccionPeriodos)['2026-2-especial']!['totalMaterias'],
      8,
    );
  });

  test('si la página cambia de formato no toca el calendario', () async {
    await sincronizador().ejecutar();
    final Map<String, Map<String, Object?>> antes =
        <String, Map<String, Object?>>{
      for (final MapEntry<String, Map<String, Object?>> e in examenes().entries)
        e.key: Map<String, Object?>.of(e.value),
    };

    html = '<html><body><p>Sitio en mantenimiento</p></body></html>';
    ahora = ahora.add(const Duration(hours: 3));
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.resultado, ResultadoEjecucion.error);
    expect(r.error, contains('FormatoNoReconocido'));
    expect(examenes(), antes);
    expect(bitacora().values.last['resultado'], 'error');
    expect(bitacora().values.last['error'], contains('FormatoNoReconocido'));
    // No avanza la última revisión: la siguiente ejecución lo reintenta.
    expect(
      almacen
          .coleccion(coleccionPeriodos)['2026-2-especial']!['ultimaRevision'],
      isNot(ahora),
    );
  });

  test('si la descarga falla registra el error y no toca nada', () async {
    final ResumenEjecucion r = await sincronizador(
      descargar: () async => throw const SocketException('No se pudo conectar'),
    ).ejecutar();

    expect(r.resultado, ResultadoEjecucion.error);
    expect(r.error, contains('No se pudo conectar'));
    expect(examenes(), isEmpty);
    expect(almacen.coleccion(coleccionPeriodos), isEmpty);
    expect(bitacora().values.single['resultado'], 'error');
  });

  test(
      'si en el mismo periodo faltan de golpe más de la mitad de las '
      'materias, no aplica nada', () async {
    await sincronizador().ejecutar();
    html = pagina(materias: 3);
    ahora = ahora.add(const Duration(hours: 3));
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.resultado, ResultadoEjecucion.error);
    expect(r.error, contains('3 materias y antes había 9'));
    expect(
      examenes()
          .values
          .where((Map<String, Object?> e) => e['enPagina'] == true),
      hasLength(9),
    );
  });

  test('si guardar en Firestore falla, lo registra como error', () async {
    almacen.fallarAlEscribir = coleccionExamenes;
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.resultado, ResultadoEjecucion.error);
    expect(r.error, contains('503'));
    expect(bitacora().values.single['resultado'], 'error');
  });

  test('un periodo nuevo queda vigente y el anterior deja de serlo', () async {
    await sincronizador().ejecutar();
    html = pagina(titulo: 'ETS Ordinario / Sem. 2027-1', materias: 2);
    ahora = ahora.add(const Duration(hours: 3));
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.periodoId, '2027-1-ordinario');
    expect(r.nuevas, hasLength(2));
    final Map<String, Map<String, Object?>> periodos =
        almacen.coleccion(coleccionPeriodos);
    expect(periodos['2027-1-ordinario']!['vigente'], isTrue);
    expect(periodos['2026-2-especial']!['vigente'], isFalse);
    // Los exámenes del periodo anterior se conservan para el historial.
    expect(examenes(), hasLength(11));
  });

  test('omite la descarga si se revisó hace poco, salvo que se fuerce',
      () async {
    await sincronizador().ejecutar();
    ahora = ahora.add(const Duration(minutes: 30));

    final ResumenEjecucion omitida = await sincronizador().ejecutar();
    expect(omitida.resultado, ResultadoEjecucion.omitida);
    expect(bitacora(), hasLength(1)); // las omitidas no se registran

    final ResumenEjecucion forzada =
        await sincronizador().ejecutar(forzar: true, origen: 'manual');
    expect(forzada.resultado, ResultadoEjecucion.sinCambios);
    expect(bitacora().values.last['origen'], 'manual');
  });

  test('si dos materias comparten clave, guarda las dos', () async {
    html = pagina(reemplazos: <String, String>{
      'ALGORITMOS BIOINSPIRADOS / IIA - 2020':
          'SISTEMAS OPERATIVOS / ISC - 2020',
    });
    final ResumenEjecucion r = await sincronizador().ejecutar();

    expect(r.nuevas, hasLength(9));
    expect(
      examenes().keys,
      containsAll(<String>[
        '2026-2-especial__sistemas-operativos-isc-2020',
        '2026-2-especial__sistemas-operativos-isc-2020-2',
      ]),
    );
  });
}
