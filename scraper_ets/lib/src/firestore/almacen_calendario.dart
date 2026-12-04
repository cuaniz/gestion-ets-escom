/// Dónde guarda el scraper el calendario.
///
/// El sincronizador solo conoce esta interfaz, así se prueba con un almacén
/// en memoria (sin internet) y en producción usa [AlmacenFirestore].
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'valores_firestore.dart';

/// Una escritura sobre un documento.
class Escritura {
  const Escritura({
    required this.coleccion,
    required this.id,
    required this.datos,
    this.soloEstosCampos = false,
  });

  final String coleccion;
  final String id;
  final Map<String, Object?> datos;

  /// `true`: solo se reemplazan los campos de [datos] y se conservan los
  /// demás del documento (p. ej. las correcciones del administrador).
  /// `false`: el documento queda exactamente igual a [datos].
  final bool soloEstosCampos;
}

abstract interface class AlmacenCalendario {
  /// Documentos de [coleccion] cuyo [campo] es igual a [valor], como
  /// `id → datos`.
  Future<Map<String, Map<String, Object?>>> consultar(
    String coleccion,
    String campo,
    Object valor,
  );

  /// Aplica las escrituras. Se envían en grupos de hasta 500; cada grupo se
  /// aplica completo o no se aplica.
  Future<void> escribir(List<Escritura> escrituras);
}

/// Error que devuelve la API de Firestore.
class ErrorFirestore implements Exception {
  const ErrorFirestore(this.codigo, this.detalle);

  final int codigo;
  final String detalle;

  @override
  String toString() => 'ErrorFirestore($codigo): $detalle';
}

/// Almacén sobre la API REST de Firestore.
///
/// El [cliente] ya debe llevar la autorización: el de una cuenta de servicio
/// en producción (no pasa por `firestore.rules`) o uno con
/// `Authorization: Bearer owner` para el emulador.
class AlmacenFirestore implements AlmacenCalendario {
  AlmacenFirestore({
    required http.Client cliente,
    required String proyecto,
    Uri? servidor,
  })  : _cliente = cliente,
        _raiz = 'projects/$proyecto/databases/(default)/documents',
        _servidor = servidor ?? Uri.parse('https://firestore.googleapis.com');

  /// Máximo de escrituras que acepta un `commit` de Firestore.
  static const int maximoPorLote = 500;

  final http.Client _cliente;
  final String _raiz;
  final Uri _servidor;

  Uri _url(String ruta) => _servidor.replace(path: '/v1/$ruta');

  @override
  Future<Map<String, Map<String, Object?>>> consultar(
    String coleccion,
    String campo,
    Object valor,
  ) async {
    final Object? respuesta = await _post('$_raiz:runQuery', <String, Object?>{
      'structuredQuery': <String, Object?>{
        'from': <Object?>[
          <String, Object?>{'collectionId': coleccion},
        ],
        'where': <String, Object?>{
          'fieldFilter': <String, Object?>{
            'field': <String, Object?>{'fieldPath': campo},
            'op': 'EQUAL',
            'value': aValorFirestore(valor),
          },
        },
      },
    });
    final Map<String, Map<String, Object?>> documentos =
        <String, Map<String, Object?>>{};
    for (final Object? fila in respuesta! as List<Object?>) {
      final Map<String, Object?>? documento =
          (fila! as Map<String, Object?>)['document'] as Map<String, Object?>?;
      if (documento == null) {
        continue; // Filas sin documento: solo informan la hora de lectura.
      }
      final String nombre = documento['name']! as String;
      documentos[nombre.split('/').last] = desdeCamposFirestore(
        (documento['fields'] as Map<String, Object?>?) ??
            const <String, Object?>{},
      );
    }
    return documentos;
  }

  @override
  Future<void> escribir(List<Escritura> escrituras) async {
    for (int i = 0; i < escrituras.length; i += maximoPorLote) {
      final Iterable<Escritura> lote = escrituras.skip(i).take(maximoPorLote);
      await _post('$_raiz:commit', <String, Object?>{
        'writes': <Object?>[
          for (final Escritura e in lote)
            <String, Object?>{
              'update': <String, Object?>{
                'name': '$_raiz/${e.coleccion}/${e.id}',
                'fields': aCamposFirestore(e.datos),
              },
              if (e.soloEstosCampos)
                'updateMask': <String, Object?>{
                  'fieldPaths': e.datos.keys.toList(),
                },
            },
        ],
      });
    }
  }

  Future<Object?> _post(String ruta, Map<String, Object?> cuerpo) async {
    final http.Response respuesta = await _cliente.post(
      _url(ruta),
      headers: <String, String>{'Content-Type': 'application/json'},
      body: jsonEncode(cuerpo),
    );
    if (respuesta.statusCode != 200) {
      throw ErrorFirestore(respuesta.statusCode, respuesta.body);
    }
    return jsonDecode(utf8.decode(respuesta.bodyBytes));
  }
}
