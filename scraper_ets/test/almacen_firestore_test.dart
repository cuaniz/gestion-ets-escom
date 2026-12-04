import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:scraper_ets/scraper_ets.dart';
import 'package:test/test.dart';

void main() {
  group('valores de Firestore', () {
    test('ida y vuelta conserva los datos', () {
      final Map<String, Object?> datos = <String, Object?>{
        'texto': 'Cálculo',
        'entero': 480,
        'decimal': 1.5,
        'verdadero': true,
        'nulo': null,
        'fecha': DateTime.utc(2026, 8, 28, 14, 30),
        'lista': <Object?>[
          <String, Object?>{'inicio': 480, 'fin': 600},
        ],
        'vacia': <Object?>[],
      };
      expect(desdeCamposFirestore(aCamposFirestore(datos)), datos);
    });

    test('usa el formato de la API REST', () {
      expect(aValorFirestore(480), <String, Object?>{'integerValue': '480'});
      expect(aValorFirestore(<Object?>[]), <String, Object?>{
        'arrayValue': <String, Object?>{},
      });
      expect(aValorFirestore(DateTime.utc(2026, 1, 2, 3, 4, 5)),
          <String, Object?>{'timestampValue': '2026-01-02T03:04:05.000Z'});
    });
  });

  group('AlmacenFirestore', () {
    late List<http.Request> peticiones;
    late Object? respuesta;
    late AlmacenFirestore almacen;

    setUp(() {
      peticiones = <http.Request>[];
      respuesta = <Object?>[];
      almacen = AlmacenFirestore(
        proyecto: 'gestion-ets',
        cliente: MockClient((http.Request p) async {
          peticiones.add(p);
          return http.Response(jsonEncode(respuesta), 200);
        }),
      );
    });

    test('consultar usa runQuery y devuelve id → datos', () async {
      respuesta = <Object?>[
        <String, Object?>{
          'document': <String, Object?>{
            'name': 'projects/gestion-ets/databases/(default)/documents/'
                'periodos/2026-2-especial',
            'fields': aCamposFirestore(<String, Object?>{'vigente': true}),
          },
        },
        <String, Object?>{'readTime': '2026-12-03T00:00:00Z'},
      ];

      final Map<String, Map<String, Object?>> r =
          await almacen.consultar('periodos', 'vigente', true);

      expect(r, <String, Object?>{
        '2026-2-especial': <String, Object?>{'vigente': true},
      });
      expect(
        peticiones.single.url.toString(),
        'https://firestore.googleapis.com/v1/projects/gestion-ets/'
        'databases/(default)/documents:runQuery',
      );
      final Map<String, Object?> cuerpo =
          jsonDecode(peticiones.single.body) as Map<String, Object?>;
      expect(jsonEncode(cuerpo), contains('"fieldPath":"vigente"'));
    });

    test('escribir manda updateMask solo cuando se piden campos sueltos',
        () async {
      respuesta = <String, Object?>{};
      await almacen.escribir(const <Escritura>[
        Escritura(
          coleccion: 'examenes',
          id: 'a',
          datos: <String, Object?>{'salon': '1105'},
          soloEstosCampos: true,
        ),
        Escritura(
          coleccion: 'bitacora_scraper',
          id: 'b',
          datos: <String, Object?>{'resultado': 'error'},
        ),
      ]);

      expect(peticiones.single.url.path, endsWith('documents:commit'));
      final List<Object?> escrituras = (jsonDecode(peticiones.single.body)
          as Map<String, Object?>)['writes']! as List<Object?>;
      final Map<String, Object?> primera =
          escrituras.first! as Map<String, Object?>;
      expect(
        (primera['update']! as Map<String, Object?>)['name'],
        'projects/gestion-ets/databases/(default)/documents/examenes/a',
      );
      expect(primera['updateMask'], <String, Object?>{
        'fieldPaths': <Object?>['salon'],
      });
      expect((escrituras.last! as Map<String, Object?>)['updateMask'], isNull);
    });

    test('divide en lotes de 500', () async {
      respuesta = <String, Object?>{};
      await almacen.escribir(<Escritura>[
        for (int i = 0; i < 501; i++)
          Escritura(
            coleccion: 'examenes',
            id: '$i',
            datos: const <String, Object?>{},
          ),
      ]);
      expect(peticiones, hasLength(2));
    });

    test('lanza ErrorFirestore si la API responde con error', () async {
      final AlmacenFirestore conError = AlmacenFirestore(
        proyecto: 'gestion-ets',
        cliente: MockClient(
          (http.Request p) async => http.Response('{"error":"denegado"}', 403),
        ),
      );
      await expectLater(
        conError.consultar('periodos', 'vigente', true),
        throwsA(isA<ErrorFirestore>()
            .having((ErrorFirestore e) => e.codigo, 'codigo', 403)),
      );
    });
  });
}
