/// Lee el calendario oficial (o un archivo HTML local) y muestra un resumen.
///
/// ```
/// dart run bin/parsear.dart                 # descarga la página oficial
/// dart run bin/parsear.dart pagina.html     # usa un archivo guardado
/// dart run bin/parsear.dart --json          # imprime todas las entradas en JSON
/// ```
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:scraper_ets/scraper_ets.dart';

Future<void> main(List<String> argumentos) async {
  final bool comoJson = argumentos.contains('--json');
  final List<String> archivos =
      argumentos.where((String a) => !a.startsWith('--')).toList();

  final String html = archivos.isEmpty
      ? await _descargar()
      : await File(archivos.first).readAsString();

  final ResultadoParseo resultado;
  try {
    resultado = parsearCalendario(html);
  } on FormatoNoReconocido catch (error) {
    stderr.writeln(error);
    exitCode = 2;
    return;
  }

  if (comoJson) {
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'titulo': resultado.titulo,
      'periodo': resultado.periodo,
      'tipoPeriodo': resultado.tipoPeriodo.name,
      'advertencias': resultado.advertencias,
      'entradas':
          resultado.entradas.map((EntradaEts e) => e.aJson()).toList(),
    }));
    return;
  }

  final List<EntradaEts> e = resultado.entradas;
  stdout
    ..writeln('Título: ${resultado.titulo}')
    ..writeln('Periodo: ${resultado.periodo} (${resultado.tipoPeriodo.name})')
    ..writeln('Materias: ${e.length}')
    ..writeln('  sin fecha: ${e.where((x) => x.fecha == null).length}')
    ..writeln('  sin horario: ${e.where((x) => x.franjas.isEmpty).length}')
    ..writeln('  con cambio de salón: '
        '${e.where((x) => x.huboCambioDeSalon).map((x) => '${x.materia} (${x.salonAnterior} → ${x.salon})').join('; ')}')
    ..writeln('  requieren proyecto: ${e.where((x) => x.requiereProyecto == true).length}')
    ..writeln('  piden enviar correo: ${e.where((x) => x.requiereCorreo).length}')
    ..writeln('  claves repetidas: ${e.length - e.map((x) => x.clave).toSet().length}')
    ..writeln('Advertencias (${resultado.advertencias.length}):');
  for (final String a in resultado.advertencias) {
    stdout.writeln('  - $a');
  }
}

Future<String> _descargar() async {
  final http.Response respuesta = await http.get(
    urlCalendarioOficial,
    headers: <String, String>{'User-Agent': 'scraper-ets (proyecto escolar)'},
  );
  if (respuesta.statusCode != 200) {
    throw HttpException(
      'La página respondió ${respuesta.statusCode}',
      uri: urlCalendarioOficial,
    );
  }
  return utf8.decode(respuesta.bodyBytes);
}
