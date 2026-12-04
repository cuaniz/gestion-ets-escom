import 'package:scraper_ets/scraper_ets.dart';
import 'package:test/test.dart';

void main() {
  // Periodo con exámenes del 24 al 28 de agosto de 2026.
  Map<String, Object?> periodo({DateTime? ultimaRevision}) => <String, Object?>{
        'primerExamen': '2026-08-24',
        'ultimoExamen': '2026-08-28',
        'ultimaRevision': ultimaRevision,
      };

  group('enTemporadaDeEts', () {
    test(
        'desde 30 días antes del primer examen hasta 2 días después del '
        'último', () {
      final List<Map<String, Object?>> p = <Map<String, Object?>>[periodo()];
      expect(enTemporadaDeEts(DateTime.utc(2026, 7, 25), p), isTrue);
      expect(enTemporadaDeEts(DateTime.utc(2026, 8, 30), p), isTrue);
      expect(enTemporadaDeEts(DateTime.utc(2026, 8, 31), p), isFalse);
      expect(enTemporadaDeEts(DateTime.utc(2026, 9, 15), p), isFalse);
    });

    test('enero, julio y los meses previos siempre son temporada', () {
      for (final int mes in <int>[1, 6, 7, 12]) {
        expect(enTemporadaDeEts(DateTime.utc(2027, mes, 10), const []), isTrue,
            reason: 'mes $mes');
      }
      expect(enTemporadaDeEts(DateTime.utc(2027, 3, 10), const []), isFalse);
    });

    test('ignora periodos sin fechas', () {
      expect(
        enTemporadaDeEts(DateTime.utc(2026, 10, 1), <Map<String, Object?>>[
          <String, Object?>{'primerExamen': null},
        ]),
        isFalse,
      );
    });
  });

  group('debeEjecutarse', () {
    test('sin datos guardados siempre se ejecuta', () {
      expect(debeEjecutarse(DateTime.utc(2026, 10, 1), const []), isTrue);
    });

    test('en temporada se ejecuta cada ~2 horas', () {
      final DateTime antes = DateTime.utc(2026, 8, 20, 10);
      final List<Map<String, Object?>> p = <Map<String, Object?>>[
        periodo(ultimaRevision: antes),
      ];
      expect(
          debeEjecutarse(antes.add(const Duration(minutes: 30)), p), isFalse);
      // GitHub puede arrancar con retraso: 1 h 20 min ya cuenta como 2 horas.
      expect(debeEjecutarse(antes.add(const Duration(minutes: 80)), p), isTrue);
    });

    test('fuera de temporada se ejecuta una vez al día', () {
      final DateTime antes = DateTime.utc(2026, 10, 1, 10);
      final List<Map<String, Object?>> p = <Map<String, Object?>>[
        periodo(ultimaRevision: antes),
      ];
      expect(debeEjecutarse(antes.add(const Duration(hours: 4)), p), isFalse);
      expect(debeEjecutarse(antes.add(const Duration(hours: 23)), p), isFalse);
      expect(
          debeEjecutarse(antes.add(const Duration(hours: 23, minutes: 30)), p),
          isTrue);
    });
  });
}
