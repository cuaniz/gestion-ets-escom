/// Texto de las **guías oficiales** de los ETS para el tutor con IA (F3.4).
///
/// La página oficial enlaza, en algunas materias, un archivo comprimido
/// (`.zip`, y a veces un `.rar` aunque se llame `.zip`) con la guía en PDF.
/// El tutor usa DeepSeek, que solo recibe texto, así que aquí se descarga
/// cada guía, se saca el PDF y se extrae su texto con `pdftotext`. El
/// resultado queda en `guias/{id}` y la app lo lee de ahí.
///
/// Para no descargar todo cada 2 horas, una guía ya guardada solo se vuelve
/// a revisar cada [diasEntreRevisiones] días, y solo se reprocesa si el
/// archivo cambió (se compara una huella de sus bytes).
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'firestore/almacen_calendario.dart';
import 'sincronizador.dart';

const String coleccionGuias = 'guias';

/// Cada cuántos días se vuelve a revisar una guía ya guardada.
const int diasEntreRevisiones = 7;

/// Máximo de caracteres que se guardan de una guía (Firestore permite
/// documentos de hasta 1 MB).
const int maximoCaracteresGuia = 200000;

/// Con menos letras que esto se considera que el PDF no tiene texto (por
/// ejemplo, una guía escaneada como imagen).
const int minimoLetrasGuia = 200;

/// Id del documento de una guía a partir de su enlace: el nombre del
/// archivo sin extensión, p. ej. `guia_ets_C718`. La app calcula el mismo id
/// (`idGuia` en `gestion_ets`), así que deben cambiar juntos.
String idGuia(String url) {
  final String archivo = Uri.tryParse(url)?.pathSegments.lastWhere(
            (String s) => s.isNotEmpty,
            orElse: () => '',
          ) ??
      '';
  final String sinExtension = archivo.contains('.')
      ? archivo.substring(0, archivo.lastIndexOf('.'))
      : archivo;
  final String limpio = sinExtension.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  return limpio.isEmpty ? 'guia' : limpio;
}

/// Huella de 64 bits (FNV-1a) de los bytes del archivo. Solo sirve para saber
/// si la guía cambió; no es para seguridad. (El scraper corre en la VM de
/// Dart, donde los enteros son de 64 bits y la multiplicación da la vuelta.)
String huellaBytes(List<int> bytes) {
  int h = 0xcbf29ce484222325;
  for (final int b in bytes) {
    h ^= b & 0xff;
    h *= 0x100000001b3;
  }
  // Dos mitades de 32 bits para escribirla sin signo.
  return ((h >> 32) & 0xffffffff).toRadixString(16).padLeft(8, '0') +
      (h & 0xffffffff).toRadixString(16).padLeft(8, '0');
}

/// Tipo de archivo según sus primeros bytes.
enum TipoArchivo { pdf, zip, rar, desconocido }

TipoArchivo tipoDeArchivo(List<int> bytes) {
  bool empieza(List<int> firma) =>
      bytes.length >= firma.length &&
      List<int>.generate(firma.length, (int i) => i)
          .every((int i) => bytes[i] == firma[i]);
  if (empieza(<int>[0x25, 0x50, 0x44, 0x46])) return TipoArchivo.pdf; // %PDF
  if (empieza(<int>[0x50, 0x4b, 0x03, 0x04])) return TipoArchivo.zip; // PK..
  if (empieza(<int>[0x52, 0x61, 0x72, 0x21])) return TipoArchivo.rar; // Rar!
  return TipoArchivo.desconocido;
}

/// Limpia el texto que da `pdftotext`: une los saltos de página, quita
/// espacios de más y deja como máximo una línea en blanco seguida.
String limpiarTextoGuia(String texto) {
  final List<String> lineas = texto
      .replaceAll('\r\n', '\n')
      .replaceAll('\f', '\n')
      .split('\n')
      .map((String l) => l.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
      .toList();
  final StringBuffer salida = StringBuffer();
  int blancas = 0;
  for (final String linea in lineas) {
    if (linea.isEmpty) {
      blancas++;
      if (blancas > 1) continue;
    } else {
      blancas = 0;
    }
    salida.writeln(linea);
  }
  return salida.toString().trim();
}

/// `true` si el texto tiene suficientes letras para servir al tutor.
bool tieneTextoUtil(String texto) =>
    RegExp(r'[A-Za-zÁÉÍÓÚáéíóúÑñ]').allMatches(texto).length >= minimoLetrasGuia;

/// Saca el PDF de un archivo y su texto. En producción usa las herramientas
/// `unar` (abre zip y rar) y `pdftotext` (poppler); en las pruebas se usa una
/// versión falsa.
abstract interface class ExtractorGuias {
  /// Bytes del primer PDF dentro de [archivo] (o el mismo archivo si ya es
  /// PDF), o `null` si no trae ninguno.
  Future<List<int>?> pdfDe(List<int> archivo);

  /// Texto del PDF.
  Future<String> textoDe(List<int> pdf);
}

/// Extractor con `unar` y `pdftotext` (se instalan en GitHub Actions).
class ExtractorConHerramientas implements ExtractorGuias {
  const ExtractorConHerramientas();

  @override
  Future<List<int>?> pdfDe(List<int> archivo) async {
    final TipoArchivo tipo = tipoDeArchivo(archivo);
    if (tipo == TipoArchivo.pdf) return archivo;
    if (tipo == TipoArchivo.desconocido) return null;

    final Directory carpeta = await Directory.systemTemp.createTemp('guia_');
    try {
      final File comprimido = File(
          '${carpeta.path}/guia.${tipo == TipoArchivo.rar ? 'rar' : 'zip'}');
      await comprimido.writeAsBytes(archivo);
      final Directory destino = Directory('${carpeta.path}/contenido');
      final ProcessResult r = await Process.run('unar', <String>[
        '-q', '-f', '-D', '-o', destino.path, comprimido.path, //
      ]);
      if (r.exitCode != 0) {
        throw ProcessException('unar', const <String>[], '${r.stderr}', r.exitCode);
      }
      final List<File> pdfs = await destino
          .list(recursive: true)
          .where((FileSystemEntity e) =>
              e is File &&
              e.path.toLowerCase().endsWith('.pdf') &&
              !e.path.contains('__MACOSX') &&
              !e.uri.pathSegments.last.startsWith('._'))
          .cast<File>()
          .toList();
      if (pdfs.isEmpty) return null;
      pdfs.sort((File a, File b) => a.path.compareTo(b.path));
      return await pdfs.first.readAsBytes();
    } finally {
      await carpeta.delete(recursive: true);
    }
  }

  @override
  Future<String> textoDe(List<int> pdf) async {
    final Directory carpeta = await Directory.systemTemp.createTemp('pdf_');
    try {
      final File archivo = File('${carpeta.path}/guia.pdf');
      await archivo.writeAsBytes(pdf);
      final ProcessResult r = await Process.run(
        'pdftotext',
        <String>['-enc', 'UTF-8', archivo.path, '-'],
        stdoutEncoding: utf8,
      );
      if (r.exitCode != 0) {
        throw ProcessException('pdftotext', const <String>[], '${r.stderr}', r.exitCode);
      }
      return r.stdout as String;
    } finally {
      await carpeta.delete(recursive: true);
    }
  }
}

/// Resultado de una ejecución de [ActualizadorGuias].
class ResumenGuias {
  int revisadas = 0;
  int nuevasOCambiadas = 0;
  int sinTexto = 0;
  final List<String> errores = <String>[];

  @override
  String toString() => 'Guías: $revisadas revisadas, $nuevasOCambiadas '
      'nuevas o cambiadas, $sinTexto sin texto, ${errores.length} con error'
      '${errores.isEmpty ? '' : '\n  - ${errores.join('\n  - ')}'}';
}

/// Revisa las guías de los exámenes que siguen en la página y guarda su
/// texto en `guias/{id}`. Una guía con error no detiene a las demás.
class ActualizadorGuias {
  ActualizadorGuias({
    required AlmacenCalendario almacen,
    required Future<List<int>> Function(String url) descargar,
    ExtractorGuias extractor = const ExtractorConHerramientas(),
    DateTime Function()? reloj,
  })  : _almacen = almacen,
        _descargar = descargar,
        _extractor = extractor,
        _reloj = reloj ?? DateTime.now;

  final AlmacenCalendario _almacen;
  final Future<List<int>> Function(String url) _descargar;
  final ExtractorGuias _extractor;
  final DateTime Function() _reloj;

  Future<ResumenGuias> ejecutar({bool forzar = false}) async {
    final ResumenGuias resumen = ResumenGuias();
    final DateTime ahora = _reloj();

    final Map<String, Map<String, Object?>> examenes =
        await _almacen.consultar(coleccionExamenes, 'enPagina', true);
    final Set<String> urls = <String>{
      for (final Map<String, Object?> e in examenes.values)
        if ((e['guiaUrl'] as String? ?? '').trim().isNotEmpty)
          (e['guiaUrl']! as String).trim(),
    };

    // Todas las guías guardadas en una sola consulta.
    final Map<String, Map<String, Object?>> guardadas =
        await _almacen.consultar(coleccionGuias, 'esGuia', true);

    final List<Escritura> escrituras = <Escritura>[];
    for (final String url in urls.toList()..sort()) {
      final String id = idGuia(url);
      final Map<String, Object?>? guardada = guardadas[id];
      final DateTime? revisada = guardada?['revisadaEn'] as DateTime?;
      if (!forzar &&
          revisada != null &&
          ahora.difference(revisada).inDays < diasEntreRevisiones) {
        continue;
      }
      resumen.revisadas++;
      try {
        final List<int> archivo = await _descargar(url);
        final String huella = huellaBytes(archivo);
        if (!forzar && guardada != null && guardada['huella'] == huella) {
          escrituras.add(Escritura(
            coleccion: coleccionGuias,
            id: id,
            datos: <String, Object?>{'revisadaEn': ahora},
            soloEstosCampos: true,
          ));
          continue;
        }
        final List<int>? pdf = await _extractor.pdfDe(archivo);
        final String texto = pdf == null
            ? ''
            : limpiarTextoGuia(await _extractor.textoDe(pdf));
        final bool util = tieneTextoUtil(texto);
        if (!util) resumen.sinTexto++;
        resumen.nuevasOCambiadas++;
        escrituras.add(Escritura(
          coleccion: coleccionGuias,
          id: id,
          datos: <String, Object?>{
            'esGuia': true,
            'url': url,
            'texto': util
                ? (texto.length > maximoCaracteresGuia
                    ? texto.substring(0, maximoCaracteresGuia)
                    : texto)
                : '',
            'caracteres': util ? texto.length : 0,
            'recortada': util && texto.length > maximoCaracteresGuia,
            'sinTexto': !util,
            'huella': huella,
            'actualizadaEn': ahora,
            'revisadaEn': ahora,
          },
        ));
      } on Exception catch (error) {
        resumen.errores.add('$id: $error');
      }
    }
    await _almacen.escribir(escrituras);
    return resumen;
  }
}

/// Descarga un archivo de guía. Lanza [HttpException] si no responde 200.
Future<List<int>> descargarArchivoGuia(String url, {http.Client? cliente}) async {
  final http.Client c = cliente ?? http.Client();
  try {
    final http.Response r = await c.get(
      Uri.parse(url),
      headers: <String, String>{'User-Agent': 'scraper-ets (proyecto escolar)'},
    ).timeout(const Duration(seconds: 60));
    if (r.statusCode != 200) {
      throw HttpException('La guía respondió ${r.statusCode}', uri: Uri.parse(url));
    }
    return r.bodyBytes;
  } finally {
    if (cliente == null) c.close();
  }
}
