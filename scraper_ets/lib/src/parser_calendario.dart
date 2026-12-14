/// Lectura de la página oficial del calendario de ETS.
///
/// Estructura esperada (HTML generado en el servidor con Materialize):
///
/// ```html
/// <h2>ETS Fuera de Calendario / Sem. 2026-2</h2>
/// <ul class="list collapsible">
///   <li>
///     <div class="collapsible-header">… <b>MATERIA / ISC - 2020</b></div>
///     <div class="collapsible-body"><span>
///       <i class="fas fa-calendar"></i> Fecha: <b>28 de ago de 2026</b><br>
///       <i class="fas fa-clock"></i> Horario: <b>8:00 a 10:00 y …</b><br>
///       … Coordinador, Correo, Salón/Laboratorio, Proyecto, Guía …
///       <i class="fas fa-info"></i> Nota: texto o HTML libre
///     </span></div>
///   </li>
/// </ul>
/// ```
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'modelos.dart';
import 'normalizadores.dart';

/// Dirección pública del calendario.
final Uri urlCalendarioOficial =
    Uri.parse('https://uteycv.escom.ipn.mx/sacad/ets/');

/// Si más de esta fracción de materias no se puede leer, se considera que la
/// página cambió de formato y se lanza [FormatoNoReconocido].
const double _maximoFraccionConError = 0.2;

/// Etiqueta de cada campo, justo después del ícono `<i ...></i>`.
final RegExp _etiquetaCampo = RegExp(
  r'</i>\s*(Fecha|Horario|Coordinador|Correo|Sal[oó]n\s*/\s*Laboratorio|Proyecto|Gu[ií]a|Nota)\s*:',
  caseSensitive: false,
);

/// Convierte el HTML de la página en entradas normalizadas.
///
/// Lanza [FormatoNoReconocido] si la página no tiene la estructura esperada
/// o si demasiadas materias no se pudieron leer. En ese caso quien llama no
/// debe tocar los datos guardados.
ResultadoParseo parsearCalendario(String html, {Uri? base}) {
  final Uri urlBase = base ?? urlCalendarioOficial;
  final Document documento = html_parser.parse(html);

  final List<Element> nodos =
      documento.querySelectorAll('h2, ul.collapsible > li');
  final List<Element> titulos =
      nodos.where((Element e) => e.localName == 'h2').toList();
  final List<Element> elementos =
      nodos.where((Element e) => e.localName == 'li').toList();

  if (elementos.isEmpty) {
    throw const FormatoNoReconocido(
      'No se encontró ninguna materia (lista "ul.collapsible > li").',
    );
  }

  final String titulo = titulos.isEmpty ? '' : _textoPlano(titulos.first.text);
  final ({String periodo, TipoPeriodo tipo}) encabezado = parsearTitulo(titulo);

  final List<EntradaEts> entradas = <EntradaEts>[];
  final List<String> advertencias = <String>[];
  int conError = 0;
  TipoPeriodo tipoActual = encabezado.tipo;

  for (final Element nodo in nodos) {
    if (nodo.localName == 'h2') {
      tipoActual = parsearTitulo(nodo.text).tipo;
      continue;
    }
    try {
      final EntradaEts entrada = _parsearElemento(
        nodo,
        urlBase,
        tipoActual,
        advertencias,
      );
      entradas.add(entrada);
    } on FormatException catch (error) {
      conError++;
      advertencias.add(error.message);
    }
  }

  if (conError > elementos.length * _maximoFraccionConError) {
    throw FormatoNoReconocido(
      'No se pudieron leer $conError de ${elementos.length} materias. '
      'Primer problema: ${advertencias.first}',
    );
  }
  if (encabezado.periodo.isEmpty) {
    advertencias.add('No se encontró el semestre en el encabezado "$titulo".');
  }

  return ResultadoParseo(
    titulo: titulo,
    periodo: encabezado.periodo,
    tipoPeriodo: encabezado.tipo,
    entradas: entradas,
    advertencias: advertencias,
  );
}

EntradaEts _parsearElemento(
  Element li,
  Uri base,
  TipoPeriodo tipo,
  List<String> advertencias,
) {
  final Element? encabezado = li.querySelector('.collapsible-header b') ??
      li.querySelector('.collapsible-header');
  final Element? cuerpo = li.querySelector('.collapsible-body');
  if (encabezado == null || cuerpo == null) {
    throw const FormatException('Una materia no tiene encabezado o cuerpo.');
  }

  final String tituloMateria = _textoPlano(encabezado.text);
  final ({String materia, String carrera, String plan}) nombre =
      _separarEncabezado(tituloMateria);
  if (nombre.carrera.isEmpty) {
    advertencias
        .add('"$tituloMateria": no se reconoció la carrera ni el plan.');
  }

  final Map<String, String> campos = _camposDelCuerpo(cuerpo.innerHtml);
  if (!campos.containsKey('fecha') ||
      !campos.containsKey('horario') ||
      !campos.containsKey('salon')) {
    throw FormatException(
      '"$tituloMateria": faltan Fecha, Horario o Salón/Laboratorio.',
    );
  }

  final Element valorFecha = _primerValor(campos['fecha']!);
  final String textoFecha = _textoPlano(valorFecha.text);
  final DateTime? fecha = parsearFecha(textoFecha);
  if (fecha == null) {
    advertencias.add('"$tituloMateria": fecha no reconocida "$textoFecha".');
  }

  final String horarioTexto =
      _textoPlano(_primerValor(campos['horario']!).text);
  final List<FranjaHoraria> franjas = parsearHorario(horarioTexto);
  if (franjas.isEmpty) {
    advertencias
        .add('"$tituloMateria": horario no reconocido "$horarioTexto".');
  }

  final String salonTexto = _textoPlano(_primerValor(campos['salon']!).text);
  final SalonInterpretado salon = parsearSalon(salonTexto);

  final ({String texto, List<String> enlaces}) nota = campos['nota'] == null
      ? (texto: '', enlaces: const <String>[])
      : _notaATexto(campos['nota']!, base);

  return EntradaEts(
    clave: claveEntrada(nombre.materia, nombre.carrera, nombre.plan),
    materia: nombre.materia,
    carrera: nombre.carrera,
    plan: nombre.plan,
    tipoPeriodo: tipo,
    fecha: fecha,
    franjas: franjas,
    horarioTexto: horarioTexto,
    coordinador: corregirMayusculas(_valorTexto(campos['coordinador'])),
    correo: validarCorreo(_valorTexto(campos['correo'])),
    salonTexto: salonTexto,
    salon: salon.actual,
    salonAnterior: salon.anterior,
    proyectoUrl: _valorEnlace(campos['proyecto'], base),
    guiaUrl: _valorEnlace(campos['guia'], base),
    nota: nota.texto,
    enlacesNota: nota.enlaces,
    requiereProyecto: detectarRequiereProyecto(nota.texto),
    requiereCorreo: detectarRequiereCorreo(nota.texto),
  );
}

/// `MATERIA / ISC - 2020` → materia, carrera y plan. Se usa la última `/`
/// porque algunos nombres de materia también la contienen.
({String materia, String carrera, String plan}) _separarEncabezado(
  String texto,
) {
  final RegExpMatch? m =
      RegExp(r'^(.*)/\s*([A-Za-z]{2,5})\s*-\s*(\d{4})\s*$').firstMatch(texto);
  if (m == null) {
    return (materia: corregirMayusculas(texto.trim()), carrera: '', plan: '');
  }
  return (
    materia: corregirMayusculas(m.group(1)!.trim()),
    carrera: m.group(2)!.toUpperCase(),
    plan: m.group(3)!,
  );
}

/// Corta el HTML del cuerpo en un fragmento por etiqueta. La clave es la
/// etiqueta normalizada: fecha, horario, coordinador, correo, salon,
/// proyecto, guia, nota.
Map<String, String> _camposDelCuerpo(String html) {
  final List<RegExpMatch> marcas = _etiquetaCampo.allMatches(html).toList();
  final Map<String, String> campos = <String, String>{};
  for (int i = 0; i < marcas.length; i++) {
    final String etiqueta = normalizarTexto(marcas[i].group(1)!);
    final String clave = etiqueta.startsWith('salon') ? 'salon' : etiqueta;
    final int fin = i + 1 < marcas.length ? marcas[i + 1].start : html.length;
    campos.putIfAbsent(clave, () => html.substring(marcas[i].end, fin));
  }
  return campos;
}

/// El valor de un campo es el primer `<b>` del fragmento.
Element _primerValor(String fragmento) {
  final DocumentFragment f = html_parser.parseFragment(fragmento);
  return f.querySelector('b') ?? (Element.tag('b')..text = f.text ?? '');
}

String _valorTexto(String? fragmento) =>
    fragmento == null ? '' : _textoPlano(_primerValor(fragmento).text);

/// Proyecto y Guía: el `href` del enlace dentro del `<b>` (vacío si no hay).
String _valorEnlace(String? fragmento, Uri base) {
  if (fragmento == null) {
    return '';
  }
  final Element? enlace = _primerValor(fragmento).querySelector('a[href]');
  return enlace == null ? '' : limpiarUrl(enlace.attributes['href']!, base);
}

const Set<String> _bloques = <String>{
  'p',
  'br',
  'div',
  'li',
  'ol',
  'ul',
  'tr',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
};

/// La nota puede traer HTML pegado desde Word u Outlook (comentarios
/// condicionales, estilos, `<p>` vacíos). Se convierte a texto plano con
/// saltos de línea y se extraen sus enlaces.
({String texto, List<String> enlaces}) _notaATexto(String fragmento, Uri base) {
  final DocumentFragment f = html_parser.parseFragment(fragmento);
  final StringBuffer buffer = StringBuffer();
  final List<String> enlaces = <String>[];

  void recorrer(Node nodo) {
    if (nodo is Text) {
      buffer.write(nodo.text);
      return;
    }
    if (nodo is! Element) {
      // Comentarios (incluye los `<!--[if gte mso 9]>` de Word).
      return;
    }
    final String nombre = nodo.localName ?? '';
    if (nombre == 'style' || nombre == 'script' || nombre == 'xml') {
      return;
    }
    if (nombre == 'a') {
      final String url = limpiarUrl(nodo.attributes['href'] ?? '', base);
      if (url.isNotEmpty && !enlaces.contains(url)) {
        enlaces.add(url);
      }
    }
    final bool esBloque = _bloques.contains(nombre);
    if (esBloque) buffer.write('\n');
    nodo.nodes.forEach(recorrer);
    if (esBloque) buffer.write('\n');
  }

  f.nodes.forEach(recorrer);

  final String texto = buffer
      .toString()
      .split('\n')
      .map(_textoPlano)
      .where((String linea) => linea.isNotEmpty)
      .join('\n');
  return (texto: texto, enlaces: enlaces);
}

/// Espacios simples (incluye los no separables) y sin bordes.
String _textoPlano(String texto) =>
    texto.replaceAll(' ', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
