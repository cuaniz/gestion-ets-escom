/// Descarga del HTML de la página oficial.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'parser_calendario.dart';

/// Tiempo máximo de espera de la página oficial.
const Duration tiempoMaximoDescarga = Duration(seconds: 60);

/// Descarga la página oficial. Lanza [HttpException] si no responde 200.
Future<String> descargarCalendarioOficial({http.Client? cliente}) async {
  final http.Client c = cliente ?? http.Client();
  try {
    final http.Response respuesta = await c.get(
      urlCalendarioOficial,
      headers: <String, String>{'User-Agent': 'scraper-ets (proyecto escolar)'},
    ).timeout(tiempoMaximoDescarga);
    if (respuesta.statusCode != 200) {
      throw HttpException(
        'La página respondió ${respuesta.statusCode}',
        uri: urlCalendarioOficial,
      );
    }
    return utf8.decode(respuesta.bodyBytes, allowMalformed: true);
  } finally {
    if (cliente == null) {
      c.close();
    }
  }
}
