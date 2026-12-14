import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/exams/data/models/entrada_oficial_mapper.dart';
import 'package:gestion_ets/features/exams/data/models/examen_model.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';

/// Entrada con el formato que guarda el scraper (`EntradaEts.aJson()`).
Map<String, dynamic> entrada({
  String materia = 'SISTEMAS OPERATIVOS',
  String carrera = 'ISC',
  String? fecha = '2026-08-28',
  List<Map<String, dynamic>> franjas = const <Map<String, dynamic>>[
    <String, dynamic>{'inicio': 8 * 60, 'fin': 10 * 60},
    <String, dynamic>{'inicio': 14 * 60, 'fin': 16 * 60},
  ],
  String nota = '',
  List<String> enlacesNota = const <String>[],
  String coordinador = 'COORDINADOR 3',
}) =>
    <String, dynamic>{
      'clave': 'sistemas-operativos-isc-2020',
      'materia': materia,
      'carrera': carrera,
      'plan': '2020',
      'tipoPeriodo': 'especial',
      'fecha': fecha,
      'franjas': franjas,
      'horarioTexto': '8:00 a 10:00 y 14:00 a 16:00',
      'coordinador': coordinador,
      'correo': 'coordinador3@example.test',
      'salonTexto': '4113-->CAMBIA A 2105/LS2',
      'salon': '2105/LS2',
      'salonAnterior': '4113',
      'proyectoUrl': '',
      'guiaUrl': 'https://uteycv.escom.ipn.mx/sacad/ets/docs/guia.zip',
      'nota': nota,
      'enlacesNota': enlacesNota,
      'requiereProyecto': null,
      'requiereCorreo': false,
    };

void main() {
  final EntradaOficialMapper mapper = EntradaOficialMapper(
    planes: <String, Map<int, List<String>>>{
      'isc': <int, List<String>>{
        4: <String>['Sistemas Operativos'],
        7: <String>['Big Data'],
      },
    },
    nombresCarrera: <String, String>{
      'isc': 'Ingeniería en Sistemas Computacionales',
    },
  );

  test('crea un examen por cada horario, con su turno', () {
    final List<ExamenModel> examenes =
        mapper.examenesDe(entrada(), periodo: '2026-2');

    expect(examenes, hasLength(2));
    expect(examenes.map((ExamenModel e) => e.id), <String>[
      '2026-2-sistemas-operativos-isc-2020-0',
      '2026-2-sistemas-operativos-isc-2020-1',
    ]);
    expect(examenes.first.fecha, DateTime(2026, 8, 28, 8));
    expect(examenes.first.turno, Turno.matutino);
    expect(examenes.last.fecha, DateTime(2026, 8, 28, 14));
    expect(examenes.last.turno, Turno.vespertino);
  });

  test('copia los campos del calendario oficial', () {
    final ExamenModel e =
        mapper.examenesDe(entrada(), periodo: '2026-2').first;

    expect(e.carreraId, 'isc');
    expect(e.carreraNombre, 'Ingeniería en Sistemas Computacionales');
    expect(e.semestre, 4);
    expect(e.plan, '2020');
    expect(e.periodo, '2026-2');
    expect(e.tipoPeriodo, TipoPeriodoEts.especial);
    expect(e.profesorEvaluador, 'COORDINADOR 3');
    expect(e.coordinadorCorreo, 'coordinador3@example.test');
    expect(e.salonNombre, '2105/LS2');
    expect(e.salonId, 'salon-2105-ls2');
    expect(e.salonAnterior, '4113');
    expect(e.guiaUrl, endsWith('guia.zip'));
    expect(e.requiereProyecto, isNull);
  });

  test('corrige las letras con acento que la página deja en minúscula', () {
    final ExamenModel e = mapper
        .examenesDe(
          entrada(
            materia: 'CáLCULO',
            coordinador: 'TONáHTIU ARTURO RAMíREZ MAGAñA',
          ),
          periodo: '2026-2',
        )
        .first;
    expect(e.profesorEvaluador, 'TONÁHTIU ARTURO RAMÍREZ MAGAÑA');
    expect(e.unidadAprendizaje, 'CÁLCULO');
  });

  test('el semestre ignora acentos y mayúsculas, y usa la parte antes de "|"',
      () {
    expect(mapper.semestreDe('SISTEMAS OPERATIVOS', 'isc'), 4);
    expect(mapper.semestreDe('BIG DATA | NON RELATIONAL DATABASES', 'isc'), 7);
  });

  test('una materia fuera del plan queda sin semestre (0)', () {
    expect(mapper.semestreDe('COMPUTACION GRAFICA | COMPUTER GRAPHICS', 'isc'),
        0);
    expect(mapper.semestreDe('SISTEMAS OPERATIVOS', 'lcd'), 0);
    final ExamenModel e = mapper
        .examenesDe(entrada(materia: 'OPTATIVA NUEVA'), periodo: '2026-2')
        .first;
    expect(e.tieneSemestre, isFalse);
  });

  test('sin horario reconocido conserva el día y el texto original', () {
    final List<ExamenModel> examenes = mapper.examenesDe(
      entrada(franjas: const <Map<String, dynamic>>[]),
      periodo: '2026-2',
    );
    expect(examenes, hasLength(1));
    expect(examenes.single.fecha, DateTime(2026, 8, 28));
    expect(examenes.single.indicaciones, contains('8:00 a 10:00'));
  });

  test('sin fecha no se genera ningún examen', () {
    expect(mapper.examenesDe(entrada(fecha: null), periodo: '2026-2'), isEmpty);
  });

  test('los enlaces de la nota se agregan si no aparecen en el texto', () {
    final ExamenModel e = mapper
        .examenesDe(
          entrada(
            nota: 'Puedes consultar la guía en: Guías de Estudio ACB',
            enlacesNota: <String>[
              'https://example.test/guias',
              'mailto:coordinador3@example.test',
            ],
          ),
          periodo: '2026-2',
        )
        .first;
    expect(e.notaProfesor.split('\n'), <String>[
      'Puedes consultar la guía en: Guías de Estudio ACB',
      'https://example.test/guias',
    ]);
  });

  test('con los planes reales, materias obligatorias reciben semestre', () {
    final EntradaOficialMapper real = EntradaOficialMapper();
    expect(real.semestreDe('CÁLCULO', 'isc'), 1);
    expect(real.semestreDe('ALGEBRA LINEAL', 'isc'), 2);
  });
}
