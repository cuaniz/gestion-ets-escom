import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/failures.dart';
import '../../../core/network/firestore_seguro.dart';
import '../domain/tutor.dart';

/// Llave y modelo de DeepSeek. Se pasan al compilar:
/// `flutter run --dart-define-from-file=deepseek.json` (ver
/// `deepseek.example.json`). Sin llave, el tutor aparece como "no
/// configurado".
const String llaveDeepSeek = String.fromEnvironment('DEEPSEEK_API_KEY');
const String modeloDeepSeek =
    String.fromEnvironment('DEEPSEEK_MODEL', defaultValue: 'deepseek-flash');

final Uri urlDeepSeek = Uri.parse('https://api.deepseek.com/chat/completions');

/// Tiempo máximo de espera de una respuesta.
const Duration limiteDeepSeek = Duration(seconds: 90);

/// Guías en `guias/{id}` (las escribe el scraper; lectura pública).
class GuiasFirestoreRepository implements GuiasRepository {
  GuiasFirestoreRepository({FirebaseFirestore Function()? firestore})
      : _firestore = firestore ?? (() => FirebaseFirestore.instance);

  final FirebaseFirestore Function() _firestore;

  @override
  Future<GuiaOficial?> guia(String url) => ejecutarEnFirestore(() async {
        final Map<String, dynamic>? d =
            (await _firestore().doc('guias/${idGuia(url)}').get()).data();
        if (d == null) return null;
        return GuiaOficial(
          texto: d['texto'] as String? ?? '',
          sinTexto: d['sinTexto'] == true,
        );
      });
}

/// Cliente de la API de chat de DeepSeek (formato compatible con OpenAI).
/// Se usa sin el "modo pensar" para que responda rápido y barato.
class ClienteDeepSeek implements ClienteIa {
  ClienteDeepSeek({
    http.Client? cliente,
    String llave = llaveDeepSeek,
    String modelo = modeloDeepSeek,
  })  : _cliente = cliente,
        _llave = llave,
        _modelo = modelo;

  final http.Client? _cliente;
  final String _llave;
  final String _modelo;

  @override
  bool get configurado => _llave.trim().isNotEmpty;

  @override
  Future<String> responder(List<Map<String, String>> mensajes) async {
    if (!configurado) {
      throw const ServerFailure(
          'El tutor no está configurado: falta la llave de DeepSeek.');
    }
    final http.Client cliente = _cliente ?? http.Client();
    try {
      final http.Response r = await cliente
          .post(
            urlDeepSeek,
            headers: <String, String>{
              'Authorization': 'Bearer $_llave',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, Object?>{
              'model': _modelo,
              'messages': mensajes,
              'thinking': <String, String>{'type': 'disabled'},
              'max_tokens': 2000,
              'stream': false,
            }),
          )
          .timeout(limiteDeepSeek);
      return interpretarRespuestaDeepSeek(r.statusCode, utf8.decode(r.bodyBytes));
    } on TimeoutException {
      throw const TimeoutFailure(
          'El tutor tardó demasiado en responder. Intenta de nuevo.');
    } on SocketException {
      throw const SinConexionFailure(
          'Sin conexión a internet: el tutor necesita internet.');
    } on http.ClientException {
      throw const SinConexionFailure(
          'No se pudo contactar al tutor. Revisa tu conexión.');
    } finally {
      if (_cliente == null) cliente.close();
    }
  }
}

/// Saca el texto de la respuesta de DeepSeek o lanza un `Failure` con un
/// mensaje entendible según el código de error de su documentación.
String interpretarRespuestaDeepSeek(int codigo, String cuerpo) {
  switch (codigo) {
    case 200:
      break;
    case 401:
      throw const CredencialesFailure(
          'La llave de DeepSeek no es válida (revisa deepseek.json).');
    case 402:
      throw const ServerFailure(
          'La cuenta de DeepSeek se quedó sin saldo.');
    case 429:
      throw const ServerFailure(
          'Demasiadas preguntas seguidas. Espera un momento.');
    case 500:
    case 503:
    case 504:
      throw const InternalServerFailure(
          'DeepSeek está saturado. Intenta en unos minutos.');
    default:
      throw ServerFailure('El tutor respondió con un error ($codigo).');
  }
  const ServerFailure invalida =
      ServerFailure('El tutor devolvió una respuesta no válida.');
  final Object? json;
  try {
    json = jsonDecode(cuerpo);
  } on FormatException {
    throw invalida;
  }
  if (json is! Map<String, dynamic> || json['choices'] is! List<dynamic>) {
    throw invalida;
  }
  final List<dynamic> opciones = json['choices'] as List<dynamic>;
  final Object? primera = opciones.isEmpty ? null : opciones.first;
  if (primera is! Map<String, dynamic>) throw invalida;
  final Object? mensaje = primera['message'];
  final Object? texto = mensaje is Map<String, dynamic> ? mensaje['content'] : null;
  if (texto is! String || texto.trim().isEmpty) {
    throw const ServerFailure('El tutor no dio una respuesta. Intenta de nuevo.');
  }
  return primera['finish_reason'] == 'length'
      ? '${textoPlano(texto)}\n\n(La respuesta se cortó por ser muy larga.)'
      : textoPlano(texto);
}

/// Contador de preguntas en `tutor_uso.<cuenta>` = `dia|usadas`.
class UsoTutorPreferencias implements UsoTutorStore {
  const UsoTutorPreferencias(this._prefs);

  final SharedPreferences _prefs;

  static String _llave(String cuentaId) => 'tutor_uso.$cuentaId';

  @override
  UsoDiario uso(String cuentaId) {
    final List<String> partes =
        (_prefs.getString(_llave(cuentaId)) ?? '').split('|');
    return partes.length == 2
        ? UsoDiario(dia: partes[0], usadas: int.tryParse(partes[1]) ?? 0)
        : const UsoDiario(dia: '', usadas: 0);
  }

  @override
  Future<void> guardar(String cuentaId, UsoDiario uso) =>
      _prefs.setString(_llave(cuentaId), '${uso.dia}|${uso.usadas}');
}
