import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/ets_process/domain/entities/ets_proceso_models.dart';
import 'package:gestion_ets/features/ets_process/domain/services/calculadora_ets.dart';

void main() {
  group('CalculadoraEts · pago compactado', () {
    test('calcula correctamente cantidad × costo unitario', () {
      expect(CalculadoraEts.calcularPagoCompactado(3, 20.0), 60.0);
      expect(CalculadoraEts.calcularPagoCompactado(1, 25.5), 25.5);
    });

    test('devuelve cero si la cantidad o costo no son positivos', () {
      expect(CalculadoraEts.calcularPagoCompactado(0, 20.0), 0.0);
      expect(CalculadoraEts.calcularPagoCompactado(-2, 20.0), 0.0);
      expect(CalculadoraEts.calcularPagoCompactado(3, 0.0), 0.0);
    });

    test('formatea montos en pesos mexicanos', () {
      expect(CalculadoraEts.formatearPesos(60), r'$60.00 MXN');
      expect(CalculadoraEts.formatearPesos(0), r'$0.00 MXN');
    });
  });

  group('CalculadoraEts · boleta IPN y calificaciones', () {
    test('valida boleta IPN de exactamente 10 dígitos', () {
      expect(CalculadoraEts.esBoletaValida('2023630123'), isTrue);
      expect(CalculadoraEts.esBoletaValida(' 2023630123 '), isTrue);
      expect(CalculadoraEts.esBoletaValida('202363012'), isFalse);
      expect(CalculadoraEts.esBoletaValida('20236301234'), isFalse);
      expect(CalculadoraEts.esBoletaValida('202363ABCD'), isFalse);
    });

    test('maneja boleta vacía según bandera obligatoria', () {
      expect(CalculadoraEts.esBoletaValida(''), isTrue);
      expect(CalculadoraEts.esBoletaValida('', obligatoria: true), isFalse);
    });

    test('evalúa calificación en escala 0-10 con mínimo aprobatorio 6.0', () {
      expect(CalculadoraEts.evaluarCalificacion(null), 'Sin calificación');
      expect(CalculadoraEts.evaluarCalificacion(5.9), 'No acreditado (5.9)');
      expect(CalculadoraEts.evaluarCalificacion(6.0), 'Aprobado (6)');
      expect(CalculadoraEts.evaluarCalificacion(8.5), 'Aprobado (8.5)');
      expect(CalculadoraEts.estaAprobado(null), isFalse);
      expect(CalculadoraEts.estaAprobado(5.5), isFalse);
      expect(CalculadoraEts.estaAprobado(6.0), isTrue);
    });
  });

  group('CalculadoraEts · elegibilidad Reglamento IPN', () {
    test('rechaza si no cursó previamente la materia', () {
      final ResultadoElegibilidadEts res = CalculadoraEts.evaluarElegibilidad(
        cursadaPreviamente: false,
        inscritoODictamen: true,
        sinTraslapes: true,
      );
      expect(res.esElegible, isFalse);
      expect(res.titulo, contains('No procede'));
    });

    test('solicita dictamen COSIE o reinscripción si no está inscrito', () {
      final ResultadoElegibilidadEts res = CalculadoraEts.evaluarElegibilidad(
        cursadaPreviamente: true,
        inscritoODictamen: false,
        sinTraslapes: true,
      );
      expect(res.esElegible, isFalse);
      expect(res.titulo, contains('dictamen'));
    });

    test('advierte ajuste de horario cuando existen traslapes', () {
      final ResultadoElegibilidadEts res = CalculadoraEts.evaluarElegibilidad(
        cursadaPreviamente: true,
        inscritoODictamen: true,
        sinTraslapes: false,
      );
      expect(res.esElegible, isFalse);
      expect(res.titulo, contains('horarios'));
    });

    test('aprueba elegibilidad cuando cumple todas las condiciones', () {
      final ResultadoElegibilidadEts res = CalculadoraEts.evaluarElegibilidad(
        cursadaPreviamente: true,
        inscritoODictamen: true,
        sinTraslapes: true,
      );
      expect(res.esElegible, isTrue);
    });
  });

  group('Modelos de proceso ETS · serialización', () {
    test('ConvocatoriaEts round-trip JSON y tolerancia a campos vacíos', () {
      final ConvocatoriaEts original = ConvocatoriaEts.porDefecto().copyWith(
        periodo: 'ETS Especial 2026-2',
        costoPorExamen: 35.0,
      );
      final ConvocatoriaEts copia = ConvocatoriaEts.fromJson(original.toJson());
      expect(copia.periodo, 'ETS Especial 2026-2');
      expect(copia.costoPorExamen, 35.0);

      final ConvocatoriaEts fallback =
          ConvocatoriaEts.fromJson(<String, dynamic>{'periodo': ''});
      expect(fallback.periodo, ConvocatoriaEts.porDefecto().periodo);
    });

    test('SeguimientoExamen round-trip JSON y copyWith', () {
      const SeguimientoExamen original = SeguimientoExamen(
        examenId: 'ex-10',
        paso: PasoTramiteEts.validado,
        folioSaes: 'SAES-9988',
        comprobanteImpreso: true,
        calificacion: 8.0,
        notas: 'Entregado en ventanilla 2',
      );
      final SeguimientoExamen desdeJson =
          SeguimientoExamen.fromJson(original.toJson());
      expect(desdeJson.examenId, 'ex-10');
      expect(desdeJson.paso, PasoTramiteEts.validado);
      expect(desdeJson.folioSaes, 'SAES-9988');
      expect(desdeJson.comprobanteImpreso, isTrue);
      expect(desdeJson.calificacion, 8.0);
      expect(desdeJson.notas, 'Entregado en ventanilla 2');

      final SeguimientoExamen sinCalif =
          desdeJson.copyWith(limpiarCalificacion: true);
      expect(sinCalif.calificacion, isNull);
    });

    test('PerfilAlumnoEts round-trip JSON y tieneDatos', () {
      const PerfilAlumnoEts vacio = PerfilAlumnoEts();
      expect(vacio.tieneDatos, isFalse);

      const PerfilAlumnoEts conDatos =
          PerfilAlumnoEts(nombre: 'Ana Pérez', boleta: '2024630001');
      final PerfilAlumnoEts reconstruido =
          PerfilAlumnoEts.fromJson(conDatos.toJson());
      expect(reconstruido.tieneDatos, isTrue);
      expect(reconstruido.nombre, 'Ana Pérez');
      expect(reconstruido.boleta, '2024630001');
    });
  });
}

