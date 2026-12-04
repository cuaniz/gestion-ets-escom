import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/exams/data/datasources/calendario_firestore_datasource.dart';
import 'package:gestion_ets/features/exams/data/models/entrada_oficial_mapper.dart';
import 'package:gestion_ets/features/exams/data/models/examen_model.dart';

/// Documento de `examenes` tal como lo guarda el scraper.
Map<String, dynamic> documento({
  String clave = 'sistemas-operativos-isc-2020',
  String materia = 'SISTEMAS OPERATIVOS',
  String fecha = '2026-08-28',
  bool enPagina = true,
  Map<String, dynamic>? correcciones,
  List<Object?>? franjas,
}) =>
    <String, dynamic>{
      'clave': clave,
      'materia': materia,
      'carrera': 'ISC',
      'plan': '2020',
      'tipoPeriodo': 'especial',
      'fecha': fecha,
      'franjas': franjas ??
          <Object?>[
            <String, dynamic>{'inicio': 8 * 60, 'fin': 10 * 60},
          ],
      'horarioTexto': '8:00 a 10:00',
      'coordinador': 'COORDINADOR 3',
      'correo': 'coordinador3@example.test',
      'salon': '2105/LS2',
      'salonAnterior': '4113',
      'proyectoUrl': '',
      'guiaUrl': '',
      'nota': '',
      'enlacesNota': <Object?>[],
      'requiereProyecto': null,
      'requiereCorreo': false,
      'periodoId': '2026-2-especial',
      'periodo': '2026-2',
      'enPagina': enPagina,
      if (correcciones != null) 'correcciones': correcciones,
    };

void main() {
  final EntradaOficialMapper mapper = EntradaOficialMapper(
    planes: <String, Map<int, List<String>>>{
      'isc': <int, List<String>>{
        4: <String>['Sistemas Operativos'],
      },
    },
    nombresCarrera: <String, String>{
      'isc': 'Ingeniería en Sistemas Computacionales',
    },
  );

  List<ExamenModel> convertir(List<Map<String, dynamic>> docs) =>
      examenesDelCalendario(<PeriodoDescargado>[
        PeriodoDescargado(
          id: '2026-2-especial',
          datos: const <String, dynamic>{'periodo': '2026-2'},
          examenes: docs,
        ),
      ], mapper);

  test('convierte los documentos del scraper en exámenes', () {
    final List<ExamenModel> examenes = convertir(<Map<String, dynamic>>[
      documento(),
    ]);

    expect(examenes, hasLength(1));
    final ExamenModel so = examenes.single;
    expect(so.unidadAprendizaje, 'SISTEMAS OPERATIVOS');
    expect(so.periodo, '2026-2');
    expect(so.semestre, 4);
    expect(so.salonNombre, '2105/LS2');
    expect(so.salonAnterior, '4113');
    expect(so.coordinadorCorreo, 'coordinador3@example.test');
    expect(so.fecha, DateTime(2026, 8, 28, 8));
  });

  test('omite las materias que ya no están en la página', () {
    expect(convertir(<Map<String, dynamic>>[documento(enPagina: false)]),
        isEmpty);
  });

  test('las correcciones del administrador ganan a los datos oficiales', () {
    final ExamenModel examen = convertir(<Map<String, dynamic>>[
      documento(correcciones: <String, dynamic>{'salon': '1105'}),
    ]).single;
    expect(examen.salonNombre, '1105');
  });

  test('acepta franjas que llegan como mapas sin tipo', () {
    final List<ExamenModel> examenes = convertir(<Map<String, dynamic>>[
      documento(franjas: <Object?>[
        <Object?, Object?>{'inicio': 14 * 60, 'fin': 16 * 60},
      ]),
    ]);
    expect(examenes.single.fecha.hour, 14);
  });

  test('ordena los exámenes por fecha', () {
    final List<ExamenModel> examenes = convertir(<Map<String, dynamic>>[
      documento(clave: 'b', materia: 'B', fecha: '2026-08-29'),
      documento(clave: 'a', materia: 'A', fecha: '2026-08-27'),
    ]);
    expect(examenes.map((ExamenModel e) => e.unidadAprendizaje),
        <String>['A', 'B']);
  });
}
