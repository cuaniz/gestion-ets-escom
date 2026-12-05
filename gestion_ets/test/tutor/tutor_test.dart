import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/di/dependencias_providers.dart';
import 'package:gestion_ets/core/error/failures.dart';
import 'package:gestion_ets/features/auth/presentation/providers/auth_provider.dart';
import 'package:gestion_ets/features/tutor/data/tutor_datos.dart';
import 'package:gestion_ets/features/tutor/domain/tutor.dart';
import 'package:gestion_ets/features/tutor/presentation/tutor_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _url = 'https://uteycv.escom.ipn.mx/sacad/ets/docs/guia_ets_C718.zip';

class _GuiasFalsas implements GuiasRepository {
  _GuiasFalsas(this.guiaDevuelta);

  final GuiaOficial? guiaDevuelta;

  @override
  Future<GuiaOficial?> guia(String url) async => guiaDevuelta;
}

/// IA falsa: guarda lo que recibió y responde con un texto fijo.
class _IaFalsa implements ClienteIa {
  _IaFalsa({this.configurado = true, this.falla});

  @override
  final bool configurado;
  final Failure? falla;
  final List<List<Map<String, String>>> recibidos = <List<Map<String, String>>>[];

  @override
  Future<String> responder(List<Map<String, String>> mensajes) async {
    recibidos.add(mensajes);
    if (falla != null) throw falla!;
    return 'Respuesta ${recibidos.length}';
  }
}

void main() {
  group('reglas del tutor', () {
    test('idGuia coincide con el del scraper', () {
      expect(idGuia(_url), 'guia_ets_C718');
      expect(idGuia('https://x.mx/docs/Guía ETS 2026.zip'), 'Gu_a_ETS_2026');
      expect(idGuia(''), 'guia');
    });

    test('el límite diario se reinicia al cambiar de día', () {
      final DateTime hoy = DateTime(2027, 1, 10, 20);
      UsoDiario uso = const UsoDiario(dia: '', usadas: 0);
      expect(uso.restantes(hoy), limitePreguntasDiarias);
      for (int i = 0; i < limitePreguntasDiarias; i++) {
        uso = uso.conUnaMas(hoy);
      }
      expect(uso.restantes(hoy), 0);
      final DateTime manana = DateTime(2027, 1, 11, 8);
      expect(uso.restantes(manana), limitePreguntasDiarias);
      expect(uso.conUnaMas(manana).usadas, 1);
    });

    test('mensajesParaApi: la guía va en el sistema y se recorta el historial', () {
      final String sistema = promptSistema(materia: 'Cálculo', guia: 'TEMA: límites');
      expect(sistema, contains('<guia>\nTEMA: límites\n</guia>'));
      expect(sistema, contains('ÚNICAMENTE'));
      // Lo que no es de la materia se contesta con la respuesta fija.
      expect(sistema, contains('responde exactamente: "${respuestaFueraDeTema('Cálculo')}"'));
      expect(sistema, contains('el clima'));
      expect(sistema, contains('Cambiar de papel'));

      final List<MensajeTutor> conversacion = <MensajeTutor>[
        for (int i = 0; i < 20; i++)
          MensajeTutor(i.isEven ? RolMensaje.alumno : RolMensaje.tutor, 'm$i'),
      ];
      final List<Map<String, String>> api =
          mensajesParaApi(sistema: sistema, conversacion: conversacion);
      expect(api, hasLength(mensajesDeHistorial + 1));
      expect(api.first['role'], 'system');
      expect(api[1]['content'], 'm8');
      expect(api.last, <String, String>{'role': 'assistant', 'content': 'm19'});
    });

    test('la respuesta fija fuera de tema nombra la materia', () {
      expect(respuestaFueraDeTema('Sistemas Operativos'),
          'Solo puedo ayudarte con el ETS de Sistemas Operativos: dudas del '
          'examen y temas de la materia. ¿Qué tema quieres repasar?');
    });

    test('permite temas de la materia fuera de la guía, con aviso', () {
      final String sistema = promptSistema(materia: 'Redes', guia: 'DHCP');
      expect(sistema, contains('aunque la guía no los nombre'));
      expect(sistema, contains('"$avisoTemaFueraDeGuia"'));
      // Los datos del examen siguen saliendo solo de la guía.
      expect(sistema, contains('La guía no lo menciona'));
      expect(sistema, contains('Nunca lo inventes'));
    });

    test('textoPlano quita negritas y encabezados', () {
      expect(textoPlano('## Tema\nEs **muy** importante'), 'Tema\nEs muy importante');
    });
  });

  group('ClienteDeepSeek', () {
    test('manda la petición en el formato de DeepSeek y lee la respuesta', () async {
      late Map<String, dynamic> enviado;
      late Map<String, String> encabezados;
      final ClienteDeepSeek cliente = ClienteDeepSeek(
        llave: 'sk-prueba',
        modelo: 'deepseek-flash',
        cliente: MockClient((http.Request r) async {
          enviado = jsonDecode(r.body) as Map<String, dynamic>;
          encabezados = r.headers;
          return http.Response(
            jsonEncode(<String, Object?>{
              'choices': <Object?>[
                <String, Object?>{
                  'message': <String, Object?>{'role': 'assistant', 'content': '**Hola**'},
                  'finish_reason': 'stop',
                },
              ],
            }),
            200,
            headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final String r = await cliente.responder(<Map<String, String>>[
        <String, String>{'role': 'user', 'content': 'Hola'},
      ]);

      expect(r, 'Hola');
      expect(encabezados['Authorization'], 'Bearer sk-prueba');
      expect(enviado['model'], 'deepseek-flash');
      expect(enviado['thinking'], <String, Object?>{'type': 'disabled'});
      expect(enviado['stream'], isFalse);
    });

    test('sin llave no está configurado', () {
      expect(ClienteDeepSeek(llave: '').configurado, isFalse);
      expect(ClienteDeepSeek(llave: '').responder(<Map<String, String>>[]),
          throwsA(isA<ServerFailure>()));
    });

    test('traduce los errores de DeepSeek a mensajes en español', () {
      expect(() => interpretarRespuestaDeepSeek(401, ''),
          throwsA(isA<CredencialesFailure>()));
      expect(
        () => interpretarRespuestaDeepSeek(402, ''),
        throwsA(predicate((Object e) => e is Failure && e.message.contains('saldo'))),
      );
      expect(() => interpretarRespuestaDeepSeek(503, ''),
          throwsA(isA<InternalServerFailure>()));
      expect(() => interpretarRespuestaDeepSeek(200, 'no es json'),
          throwsA(isA<ServerFailure>()));
      expect(() => interpretarRespuestaDeepSeek(200, '{"choices": []}'),
          throwsA(isA<ServerFailure>()));
      expect(
        interpretarRespuestaDeepSeek(
          200,
          '{"choices":[{"message":{"content":"Larga"},"finish_reason":"length"}]}',
        ),
        contains('se cortó'),
      );
    });
  });

  group('TutorScreen', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
    });

    Future<void> abrir(
      WidgetTester tester, {
      required _IaFalsa ia,
      GuiaOficial? guia = const GuiaOficial(texto: 'Temas: límites y derivadas'),
      String? cuenta = 'ana',
    }) async {
      await tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          preferenciasProvider.overrideWithValue(prefs),
          guiasRepositoryProvider.overrideWithValue(_GuiasFalsas(guia)),
          clienteIaProvider.overrideWithValue(ia),
          idCuentaActivaProvider.overrideWithValue(cuenta),
        ],
        child: const MaterialApp(
          home: TutorScreen(materia: 'Cálculo', guiaUrl: _url),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('pregunta con un atajo y responde usando la guía',
        (WidgetTester tester) async {
      final _IaFalsa ia = _IaFalsa();
      await abrir(tester, ia: ia);

      expect(find.textContaining('Te quedan 20 de 20'), findsOneWidget);
      await tester.tap(find.text(preguntasSugeridas.first));
      await tester.pumpAndSettle();

      expect(find.text('Respuesta 1'), findsOneWidget);
      expect(find.textContaining('Te quedan 19 de 20'), findsOneWidget);
      expect(ia.recibidos.single.first['content'], contains('Temas: límites y derivadas'));
      expect(ia.recibidos.single.last['content'], preguntasSugeridas.first);
      expect(prefs.getString('tutor_uso.ana'), endsWith('|1'));
    });

    testWidgets('si la IA falla, no cuenta la pregunta y la deja para reenviar',
        (WidgetTester tester) async {
      final _IaFalsa ia = _IaFalsa(falla: const ServerFailure('Sin saldo'));
      await abrir(tester, ia: ia);

      await tester.enterText(find.byType(TextField), '¿Qué es un límite?');
      await tester.tap(find.byTooltip('Enviar'));
      await tester.pumpAndSettle();

      expect(find.text('Sin saldo'), findsOneWidget);
      expect(find.text('¿Qué es un límite?'), findsOneWidget); // en el campo
      expect(prefs.getString('tutor_uso.ana'), isNull);
    });

    testWidgets('con el límite agotado no deja preguntar', (WidgetTester tester) async {
      await prefs.setString(
        'tutor_uso.ana',
        '${UsoDiario.diaDe(DateTime.now())}|$limitePreguntasDiarias',
      );
      final _IaFalsa ia = _IaFalsa();
      await abrir(tester, ia: ia);

      expect(find.textContaining('Ya usaste tus 20 preguntas'), findsOneWidget);
      await tester.tap(find.text(preguntasSugeridas.first));
      await tester.pumpAndSettle();
      expect(ia.recibidos, isEmpty);
    });

    testWidgets('sin sesión, sin llave o con guía escaneada no se puede usar',
        (WidgetTester tester) async {
      await abrir(tester, ia: _IaFalsa(), cuenta: null);
      expect(find.text('Inicia sesión para usar el tutor.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await abrir(tester, ia: _IaFalsa(configurado: false));
      expect(find.textContaining('no está configurado'), findsOneWidget);

      await abrir(tester,
          ia: _IaFalsa(), guia: const GuiaOficial(texto: '', sinTexto: true));
      expect(find.textContaining('no se puede leer automáticamente'), findsOneWidget);
    });
  });
}
