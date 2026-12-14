import 'package:scraper_ets/scraper_ets.dart';
import 'package:test/test.dart';

void main() {
  group('parsearHorario', () {
    test('formato "8:00 a 10:00 y 14:00 a 16:00"', () {
      expect(parsearHorario('8:00 a 10:00 y 14:00 a 16:00'), <FranjaHoraria>[
        const FranjaHoraria(8 * 60, 10 * 60),
        const FranjaHoraria(14 * 60, 16 * 60),
      ]);
    });

    test('formato "11:00-13:00hrs a 17:00-19:00hrs"', () {
      expect(parsearHorario('11:00-13:00hrs a 17:00-19:00hrs'), <FranjaHoraria>[
        const FranjaHoraria(11 * 60, 13 * 60),
        const FranjaHoraria(17 * 60, 19 * 60),
      ]);
    });

    test('una sola franja y minutos distintos de cero', () {
      expect(parsearHorario('7:30 a 9:30'),
          <FranjaHoraria>[const FranjaHoraria(7 * 60 + 30, 9 * 60 + 30)]);
    });

    test('devuelve vacío si no hay horas, son impares o están al revés', () {
      expect(parsearHorario('Por definir'), isEmpty);
      expect(parsearHorario('8:00 a 10:00 y 14:00'), isEmpty);
      expect(parsearHorario('10:00 a 8:00'), isEmpty);
    });

    test('el turno se deduce de la hora de inicio', () {
      final List<FranjaHoraria> f = parsearHorario('11:00-13:00 y 14:00-16:00');
      expect(f.first.esMatutina, isTrue);
      expect(f.last.esMatutina, isFalse);
      expect(f.first.toString(), '11:00–13:00');
    });
  });

  group('parsearSalon', () {
    test('cambio anunciado con "-->CAMBIA A"', () {
      final SalonInterpretado s = parsearSalon('4113-->CAMBIA A 2105/LS2');
      expect(s.actual, '2105/LS2');
      expect(s.anterior, '4113');
    });

    test('acepta variantes de flecha y minúsculas', () {
      final SalonInterpretado s = parsearSalon('1202 -> cambia a 3010');
      expect(s.actual, '3010');
      expect(s.anterior, '1202');
    });

    test('rangos y combinaciones se conservan tal cual', () {
      for (final String texto in <String>[
        '1203-1204',
        '1111 y 1112',
        '3007 (Lab Digitales 1)',
        '2104/LS1',
      ]) {
        final SalonInterpretado s = parsearSalon(texto);
        expect(s.actual, texto);
        expect(s.anterior, isEmpty);
      }
    });
  });

  group('parsearFecha', () {
    test('mes abreviado y mes completo', () {
      expect(parsearFecha('28 de ago de 2026'), DateTime(2026, 8, 28));
      expect(parsearFecha('28 de agosto de 2026'), DateTime(2026, 8, 28));
      expect(parsearFecha('5 de Ene. de 2027'), DateTime(2027, 1, 5));
      expect(parsearFecha('14 de septiembre de 2026'), DateTime(2026, 9, 14));
    });

    test('formato desconocido devuelve null', () {
      expect(parsearFecha('2026-08-28'), isNull);
      expect(parsearFecha('28 de xyz de 2026'), isNull);
    });
  });

  group('parsearTitulo', () {
    test('fuera de calendario es especial', () {
      final r = parsearTitulo('ETS Fuera de Calendario / Sem. 2026-2');
      expect(r.periodo, '2026-2');
      expect(r.tipo, TipoPeriodo.especial);
    });

    test('ordinario con el semestre pegado', () {
      final r = parsearTitulo('ETS Ordinario - Sem. 20262');
      expect(r.periodo, '2026-2');
      expect(r.tipo, TipoPeriodo.ordinario);
    });
  });

  group('limpiarUrl', () {
    final Uri base = Uri.parse('https://uteycv.escom.ipn.mx/sacad/ets/');

    test('resuelve rutas relativas y quita el parámetro be', () {
      expect(
        limpiarUrl('./docs/proy_ets_C718.pdf?be=1962338367', base),
        'https://uteycv.escom.ipn.mx/sacad/ets/docs/proy_ets_C718.pdf',
      );
    });

    test('conserva otros parámetros y enlaces absolutos', () {
      expect(
        limpiarUrl('https://example.test/a.zip?dl=0&be=5', base),
        'https://example.test/a.zip?dl=0',
      );
      expect(limpiarUrl('', base), isEmpty);
    });
  });

  group('detectarRequiereProyecto', () {
    test('frases afirmativas', () {
      expect(
        detectarRequiereProyecto(
            'El examen es teórico-Práctico, se requiere proyecto'),
        isTrue,
      );
      expect(
        detectarRequiereProyecto('El examen-proyecto solo se podrá entregar…'),
        isTrue,
      );
    });

    test('frases negativas no se marcan como requisito', () {
      expect(detectarRequiereProyecto('no se requiere proyecto'), isFalse);
      expect(
          detectarRequiereProyecto('El examen será teórico, no hay proyecto'),
          isFalse);
    });

    test('sin mención o mención ambigua devuelve null', () {
      expect(detectarRequiereProyecto('Llevar calculadora'), isNull);
      expect(
        detectarRequiereProyecto('Insumos para desarrollar el proyecto'),
        isNull,
      );
    });
  });

  test('detectarRequiereCorreo', () {
    expect(
      detectarRequiereCorreo(
          'deberá enviar inmediatamente un correo electrónico a x@example.test'),
      isTrue,
    );
    expect(detectarRequiereCorreo('Correo: x@example.test'), isFalse);
    expect(detectarRequiereCorreo(''), isFalse);
  });

  test('normalizarTexto y claveEntrada ignoran acentos y mayúsculas', () {
    expect(normalizarTexto('  MINERÍA   de Datos '), 'mineria de datos');
    expect(claveEntrada('Minería de Datos', 'LCD', '2020'),
        'mineria-de-datos-lcd-2020');
    expect(claveEntrada('MINERIA DE DATOS', 'lcd', '2020'),
        claveEntrada('Minería de datos', 'LCD', '2020'));
  });

  test('validarCorreo', () {
    expect(validarCorreo(' a.b@ipn.mx '), 'a.b@ipn.mx');
    expect(validarCorreo('sin correo'), isEmpty);
    expect(validarCorreo(''), isEmpty);
  });

  group('corregirMayusculas', () {
    test('pasa a mayúscula las letras con acento y la ñ de un nombre en '
        'mayúsculas', () {
      expect(corregirMayusculas('TONáHTIU ARTURO RAMíREZ ROMERO'),
          'TONÁHTIU ARTURO RAMÍREZ ROMERO');
      expect(corregirMayusculas('ULISES VéLEZ SALDAñA'), 'ULISES VÉLEZ SALDAÑA');
      expect(corregirMayusculas('JESúS GóMEZ-VáSQUEZ'), 'JESÚS GÓMEZ-VÁSQUEZ');
    });

    test('no cambia textos escritos normal ni los ya correctos', () {
      expect(corregirMayusculas('María José Ramírez de la Peña'),
          'María José Ramírez de la Peña');
      expect(corregirMayusculas('ÁLGEBRA LINEAL'), 'ÁLGEBRA LINEAL');
      expect(corregirMayusculas('JOSé de la CRUZ'), 'JOSÉ de la CRUZ');
      expect(corregirMayusculas('2105/LS2'), '2105/LS2');
      expect(corregirMayusculas(''), '');
    });

    test('no toca palabras con una sola mayúscula', () {
      expect(corregirMayusculas('Né Ló'), 'Né Ló');
    });
  });
}
