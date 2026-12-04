import 'dart:io';

import 'package:scraper_ets/scraper_ets.dart';
import 'package:test/test.dart';

import 'sincronizador_test.dart' show AlmacenEnMemoria;

/// Extractor falso: el "archivo" es el texto mismo; `SIN_PDF` simula un
/// comprimido sin PDF dentro.
class _ExtractorFalso implements ExtractorGuias {
  int llamadas = 0;

  @override
  Future<List<int>?> pdfDe(List<int> archivo) async {
    llamadas++;
    return String.fromCharCodes(archivo) == 'SIN_PDF' ? null : archivo;
  }

  @override
  Future<String> textoDe(List<int> pdf) async => String.fromCharCodes(pdf);
}

const String _url1 = 'https://uteycv.escom.ipn.mx/sacad/ets/docs/guia_ets_C718.zip';
const String _url2 = 'https://uteycv.escom.ipn.mx/sacad/ets/docs/guia_ets_A201.zip';

String _guiaLarga(String tema) =>
    'Guía de $tema\n\n\n\nTemas:   límites,   derivadas\f${'Ejercicio de práctica. ' * 20}';

void main() {
  test('idGuia usa el nombre del archivo sin extensión', () {
    expect(idGuia(_url1), 'guia_ets_C718');
    expect(idGuia('https://x.mx/docs/Guía ETS 2026.zip'), 'Gu_a_ETS_2026');
    expect(idGuia('https://x.mx/'), 'guia');
  });

  test('huellaBytes distingue archivos distintos y repite la misma', () {
    expect(huellaBytes(<int>[1, 2, 3]), huellaBytes(<int>[1, 2, 3]));
    expect(huellaBytes(<int>[1, 2, 3]), isNot(huellaBytes(<int>[1, 2, 4])));
    expect(huellaBytes(<int>[]), hasLength(16));
  });

  test('tipoDeArchivo reconoce PDF, ZIP y RAR por sus primeros bytes', () {
    expect(tipoDeArchivo('%PDF-1.7'.codeUnits), TipoArchivo.pdf);
    expect(tipoDeArchivo(<int>[0x50, 0x4b, 0x03, 0x04, 0]), TipoArchivo.zip);
    expect(tipoDeArchivo('Rar!\x1a\x07'.codeUnits), TipoArchivo.rar);
    expect(tipoDeArchivo('<html>'.codeUnits), TipoArchivo.desconocido);
  });

  test('limpiarTextoGuia quita espacios y líneas en blanco de más', () {
    expect(limpiarTextoGuia('Uno   dos\r\n\n\n\nTres\fCuatro  '),
        'Uno dos\n\nTres\nCuatro');
  });

  group('ActualizadorGuias', () {
    late AlmacenEnMemoria almacen;
    late _ExtractorFalso extractor;
    late Map<String, String> archivos;
    DateTime ahora = DateTime.utc(2026, 12, 4, 12);

    ActualizadorGuias actualizador() => ActualizadorGuias(
          almacen: almacen,
          descargar: (String url) async {
            final String? a = archivos[url];
            if (a == null) throw const HttpException('404');
            return a.codeUnits;
          },
          extractor: extractor,
          reloj: () => ahora,
        );

    setUp(() {
      almacen = AlmacenEnMemoria();
      extractor = _ExtractorFalso();
      ahora = DateTime.utc(2026, 12, 4, 12);
      archivos = <String, String>{_url1: _guiaLarga('Cálculo'), _url2: 'SIN_PDF'};
      almacen.coleccion(coleccionExamenes)
        ..['a'] = <String, Object?>{'enPagina': true, 'guiaUrl': _url1}
        ..['b'] = <String, Object?>{'enPagina': true, 'guiaUrl': _url1}
        ..['c'] = <String, Object?>{'enPagina': true, 'guiaUrl': _url2}
        ..['d'] = <String, Object?>{'enPagina': true, 'guiaUrl': ''}
        ..['e'] = <String, Object?>{'enPagina': false, 'guiaUrl': 'https://x.mx/vieja.zip'};
    });

    test('guarda el texto de cada guía una sola vez', () async {
      final ResumenGuias r = await actualizador().ejecutar();

      expect(r.revisadas, 2);
      expect(r.sinTexto, 1);
      final Map<String, Object?> guia = almacen.coleccion(coleccionGuias)['guia_ets_C718']!;
      expect(guia['texto'], startsWith('Guía de Cálculo\n\nTemas: límites, derivadas\nEjercicio'));
      expect(guia['sinTexto'], isFalse);
      expect(guia['url'], _url1);
      expect(guia['esGuia'], isTrue);
      expect(almacen.coleccion(coleccionGuias)['guia_ets_A201']!['sinTexto'], isTrue);
      expect(almacen.coleccion(coleccionGuias).containsKey('vieja'), isFalse);
    });

    test('no vuelve a revisar antes de 7 días ni reprocesa si no cambió', () async {
      await actualizador().ejecutar();
      expect(extractor.llamadas, 2);

      ahora = ahora.add(const Duration(days: 3));
      expect((await actualizador().ejecutar()).revisadas, 0);

      ahora = ahora.add(const Duration(days: 5));
      final ResumenGuias r = await actualizador().ejecutar();
      expect(r.revisadas, 2);
      expect(r.nuevasOCambiadas, 0);
      expect(extractor.llamadas, 2);
      expect(almacen.coleccion(coleccionGuias)['guia_ets_C718']!['revisadaEn'], ahora);
    });

    test('si la guía cambió, se vuelve a extraer', () async {
      await actualizador().ejecutar();
      archivos[_url1] = _guiaLarga('Cálculo Aplicado');
      final ResumenGuias r = await actualizador().ejecutar(forzar: true);
      expect(r.nuevasOCambiadas, 2);
      expect(almacen.coleccion(coleccionGuias)['guia_ets_C718']!['texto'],
          startsWith('Guía de Cálculo Aplicado'));
    });

    test('una guía que no se descarga no detiene a las demás', () async {
      archivos.remove(_url2);
      final ResumenGuias r = await actualizador().ejecutar();
      expect(r.errores, hasLength(1));
      expect(r.errores.single, startsWith('guia_ets_A201'));
      expect(almacen.coleccion(coleccionGuias).containsKey('guia_ets_C718'), isTrue);
    });
  });
}
