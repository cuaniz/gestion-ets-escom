import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/ubicacion/domain/ubicacion_salon.dart';
import 'package:gestion_ets/features/ubicacion/presentation/esquema_ubicacion_salon.dart';

import '../helpers/datos_prueba.dart';

UbicacionSalon u(int edificio, int piso, List<int> salones, [String lab = '']) =>
    UbicacionSalon(edificio: edificio, piso: piso, salones: salones, laboratorio: lab);

void main() {
  group('interpretarSalon (casos reales de la página oficial)', () {
    test('código simple: Edificio-Piso-Salón', () {
      expect(interpretarSalon('3212'), u(3, 2, <int>[12]));
      expect(interpretarSalon('2005'), u(2, 0, <int>[5]));
      expect(interpretarSalon(' 4113 '), u(4, 1, <int>[13]));
    });

    test('laboratorios', () {
      expect(interpretarSalon('2105/LS2'), u(2, 1, <int>[5], 'Lab. LS2'));
      expect(interpretarSalon('4013/LIA2'), u(4, 0, <int>[13], 'Lab. LIA2'));
      expect(interpretarSalon('3007 (Lab Digitales 1)'),
          u(3, 0, <int>[7], 'Lab Digitales 1'));
    });

    test('varios salones y rangos', () {
      expect(interpretarSalon('1203-1204'), u(1, 2, <int>[3, 4]));
      expect(interpretarSalon('1202-1205'), u(1, 2, <int>[2, 3, 4, 5]));
      expect(interpretarSalon('1111 y 1112'), u(1, 1, <int>[11, 12]));
      // Errores de captura: se usa lo que sí se entiende.
      expect(interpretarSalon('1209-12011'), u(1, 2, <int>[9]));
    });

    test('formato de los datos de ejemplo de la app', () {
      expect(interpretarSalon('Edificio 1 · Salón 002'), u(1, 0, <int>[2]));
      expect(interpretarSalon('Edificio 3 · Salón 212'), u(3, 2, <int>[12]));
    });

    test('sin código reconocible no hay ubicación', () {
      expect(interpretarSalon(''), isNull);
      expect(interpretarSalon('Por asignar'), isNull);
      expect(interpretarSalon('5212'), isNull); // no hay edificio 5
      expect(interpretarSalon('1312'), isNull); // no hay piso 3
      expect(interpretarSalon('12345'), isNull);
    });

    test('textos para mostrar', () {
      expect(u(3, 2, <int>[12]).descripcion, 'Edificio 3 · Piso 2 · Salón 12');
      expect(u(2, 0, <int>[5], 'Lab. LS2').descripcion,
          'Edificio 2 · Planta baja · Salón 05 · Lab. LS2');
      expect(u(1, 2, <int>[3, 4]).etiquetaSalones, 'Salones 03 y 04');
      expect(u(1, 2, <int>[2, 3, 4, 5]).etiquetaSalones, 'Salones 02 a 05');
    });
  });

  group('esquema', () {
    testWidgets('marca el edificio y el piso del examen', (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: EsquemaUbicacionSalon(ubicacion: u(3, 2, <int>[12])),
        ),
      ));

      for (int e = 1; e <= 4; e++) {
        expect(find.text('Edif. $e'), findsOneWidget);
      }
      final Finder aqui = find.byKey(const Key('piso-del-examen'));
      expect(aqui, findsOneWidget);
      expect(find.descendant(of: aqui, matching: find.text('12')), findsOneWidget);
      expect(find.text('Edificio 3 · Piso 2 · Salón 12'), findsOneWidget);
    });

    testWidgets('la tarjeta del detalle no aparece si el salón no tiene código',
        (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              TarjetaUbicacionSalon(examen: examenDePrueba(id: 'a', salonNombre: '4113')),
              TarjetaUbicacionSalon(examen: examenDePrueba(id: 'b', salonNombre: 'Por asignar')),
            ],
          ),
        ),
      ));

      expect(find.text('Ubicación del salón'), findsOneWidget);
      expect(find.text('Edificio 4 · Piso 1 · Salón 13'), findsOneWidget);
    });
  });
}
