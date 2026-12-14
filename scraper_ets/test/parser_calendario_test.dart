import 'dart:io';

import 'package:scraper_ets/scraper_ets.dart';
import 'package:test/test.dart';

/// `test/fixtures/calendario_ets_muestra.html` es una copia recortada de la
/// página oficial (9 de 173 materias, periodo 2026-2) con los nombres y
/// correos de los coordinadores reemplazados por datos ficticios.
void main() {
  late ResultadoParseo resultado;

  setUpAll(() {
    final String html =
        File('test/fixtures/calendario_ets_muestra.html').readAsStringSync();
    resultado = parsearCalendario(html);
  });

  EntradaEts entrada(String materia, String carrera) =>
      resultado.entradas.firstWhere(
          (EntradaEts e) => e.materia == materia && e.carrera == carrera);

  test('lee encabezado, periodo y todas las materias sin advertencias', () {
    expect(resultado.titulo, 'ETS Fuera de Calendario / Sem. 2026-2');
    expect(resultado.periodo, '2026-2');
    expect(resultado.tipoPeriodo, TipoPeriodo.especial);
    expect(resultado.entradas, hasLength(9));
    expect(resultado.advertencias, isEmpty);
    expect(
      resultado.entradas.map((EntradaEts e) => e.clave).toSet(),
      hasLength(9),
      reason: 'Cada materia debe tener una clave distinta',
    );
  });

  test('separa todos los campos de una materia', () {
    final EntradaEts e = entrada('ALGORITMOS BIOINSPIRADOS', 'IIA');
    expect(e.plan, '2020');
    expect(e.tipoPeriodo, TipoPeriodo.especial);
    expect(e.fecha, DateTime(2026, 8, 28));
    expect(e.franjas, const <FranjaHoraria>[
      FranjaHoraria(8 * 60, 10 * 60),
      FranjaHoraria(14 * 60, 16 * 60),
    ]);
    expect(e.coordinador, 'COORDINADOR 1');
    expect(e.correo, 'coordinador1@example.test');
    expect(e.salon, '1202');
    expect(e.proyectoUrl, isEmpty);
    expect(e.nota, isEmpty);
    expect(e.clave, 'algoritmos-bioinspirados-iia-2020');
  });

  test('segundo formato de horario y enlace de proyecto sin parámetro be', () {
    final EntradaEts e = entrada('ADMINISTRACIÓN DE SERVICIOS EN RED', 'ISC');
    expect(e.horarioTexto, '11:00-13:00hrs a 17:00-19:00hrs');
    expect(e.franjas, const <FranjaHoraria>[
      FranjaHoraria(11 * 60, 13 * 60),
      FranjaHoraria(17 * 60, 19 * 60),
    ]);
    expect(e.proyectoUrl,
        'https://uteycv.escom.ipn.mx/sacad/ets/docs/proy_ets_C718.pdf');
    expect(e.guiaUrl,
        'https://uteycv.escom.ipn.mx/sacad/ets/docs/guia_ets_C718.zip');
  });

  test('detecta el cambio de salón', () {
    final EntradaEts e = entrada('SISTEMAS OPERATIVOS', 'ISC');
    expect(e.salonTexto, '4113-->CAMBIA A 2105/LS2');
    expect(e.salon, '2105/LS2');
    expect(e.salonAnterior, '4113');
    expect(e.huboCambioDeSalon, isTrue);
  });

  test('etiquetas de la nota: proyecto y correo', () {
    final EntradaEts mineria = entrada('MINERÍA DE DATOS', 'LCD');
    expect(mineria.requiereProyecto, isTrue);
    expect(mineria.requiereCorreo, isTrue);

    expect(entrada('SISTEMAS EN CHIP', 'ISC').requiereProyecto, isTrue);
    expect(entrada('FUNDAMENTOS DE DISEÑO DIGITAL', 'ISC').requiereProyecto,
        isFalse);
    expect(entrada('ALGORITMOS BIOINSPIRADOS', 'IIA').requiereProyecto, isNull);
  });

  test('limpia el HTML pegado desde Word y conserva los saltos de línea', () {
    final EntradaEts chip = entrada('SISTEMAS EN CHIP', 'ISC');
    expect(chip.nota.split('\n'), contains('Examen teorico: 30%'));

    final EntradaEts word =
        entrada('MATEMÁTICAS AVANZADAS PARA LA CIENCIA DE DATOS', 'LCD');
    expect(word.nota, isNot(contains('mso')));
    expect(word.nota, isNot(contains('<')));
    expect(word.nota, startsWith('Dichas'));
  });

  test('un correo vacío queda vacío', () {
    final EntradaEts e = entrada(
        'APLICACIONES DE INTELIGENCIA ARTIFICIAL EN SISTEMAS EMBEBIDOS', 'IIA');
    expect(e.correo, isEmpty);
  });

  test('cada sección toma su tipo de periodo de su encabezado', () {
    final String html = '''
<h2>ETS Ordinario - Sem. 20271</h2>
<ul class="list collapsible">${_li('CÁLCULO / ISC - 2020')}</ul>
<h2>ETS Fuera de Calendario / Sem. 2027-1</h2>
<ul class="list collapsible">${_li('FÍSICA / IIA - 2020')}</ul>''';
    final ResultadoParseo r = parsearCalendario(html);
    expect(r.periodo, '2027-1');
    expect(r.entradas.map((EntradaEts e) => e.tipoPeriodo),
        <TipoPeriodo>[TipoPeriodo.ordinario, TipoPeriodo.especial]);
  });

  test('una página sin la lista esperada lanza FormatoNoReconocido', () {
    expect(
      () => parsearCalendario('<html><body><p>Mantenimiento</p></body></html>'),
      throwsA(isA<FormatoNoReconocido>()),
    );
  });

  test('si muchas materias vienen incompletas lanza FormatoNoReconocido', () {
    const String roto = '''
<h2>ETS Ordinario - Sem. 20271</h2>
<ul class="list collapsible">
  <li><div class="collapsible-header"><b>A / ISC - 2020</b></div>
      <div class="collapsible-body"><span>Otro formato</span></div></li>
  <li><div class="collapsible-header"><b>B / ISC - 2020</b></div>
      <div class="collapsible-body"><span>Otro formato</span></div></li>
</ul>''';
    expect(() => parsearCalendario(roto), throwsA(isA<FormatoNoReconocido>()));
  });

  test('un horario irreconocible genera advertencia, no error', () {
    final ResultadoParseo r = parsearCalendario('''
<h2>ETS Ordinario - Sem. 20271</h2>
<ul class="list collapsible">${_li('REDES / ISC - 2020', horario: 'Por definir')}</ul>''');
    expect(r.entradas.single.franjas, isEmpty);
    expect(r.entradas.single.horarioTexto, 'Por definir');
    expect(r.advertencias.single, contains('horario no reconocido'));
  });

  test('corrige las letras con acento que la página deja en minúscula', () {
    final ResultadoParseo r = parsearCalendario('''
<h2>ETS Ordinario - Sem. 20271</h2>
<ul class="list collapsible">${_li('ALGORITMOS / ISC - 2020', coordinador: 'TONáHTIU RAMíREZ MAGAñA')}</ul>''');
    expect(r.entradas.single.coordinador, 'TONÁHTIU RAMÍREZ MAGAÑA');
  });
}

String _li(
  String titulo, {
  String horario = '8:00 a 10:00',
  String coordinador = 'COORDINADOR 1',
}) =>
    '''
<li><div class="collapsible-header"><span><b>$titulo</b></span></div>
<div class="collapsible-body"><span>
<i class="fas fa-calendar"></i> Fecha: <b>11 de ene de 2027</b><br>
<i class="fas fa-clock"></i> Horario: <b>$horario</b><br>
<i class="fas fa-user"></i> Coordinador: <b>$coordinador</b><br>
<i class="fas fa-at"></i> Salón/Laboratorio: <b>1202</b><br>
<i class="fas fa-info"></i> Nota:
</span></div></li>''';
