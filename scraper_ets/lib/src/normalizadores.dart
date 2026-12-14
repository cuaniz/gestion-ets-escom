/// Funciones puras que convierten los textos de la página oficial en datos
/// estructurados. Cada una se prueba por separado en
/// `test/normalizadores_test.dart`.
library;

import 'modelos.dart';

/// Minúsculas, sin acentos y con espacios simples. Se usa para comparar y
/// para buscar frases en las notas.
String normalizarTexto(String texto) {
  const String conAcento = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const String sinAcento = 'aaaaaeeeeiiiiooooouuuunc';
  final StringBuffer salida = StringBuffer();
  for (final int codigo in texto.toLowerCase().runes) {
    final String letra = String.fromCharCode(codigo);
    final int i = conAcento.indexOf(letra);
    salida.write(i >= 0 ? sinAcento[i] : letra);
  }
  return salida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// La página oficial escribe los nombres de los coordinadores en mayúsculas,
/// pero deja en minúscula las letras con acento y la ñ (`RAMíREZ`,
/// `MAGAñA`): su servidor solo convierte las letras sin acento. Esta función
/// pasa a mayúsculas cada palabra que ya está en mayúsculas salvo esas
/// letras (`RAMíREZ` → `RAMÍREZ`). Una palabra escrita normal (`Ramírez`,
/// `de`) no cambia porque tiene minúsculas sin acento.
String corregirMayusculas(String texto) {
  return texto.replaceAllMapped(RegExp(r'\S+'), (Match m) {
    final String palabra = m[0]!;
    if (RegExp('[a-z]').hasMatch(palabra)) {
      return palabra;
    }
    // Se piden al menos dos mayúsculas para no tocar palabras cortas
    // como `Né`, donde no se puede saber si iba todo en mayúsculas.
    final int mayusculas = palabra
        .split('')
        .where((String letra) => letra != letra.toLowerCase())
        .length;
    return mayusculas >= 2 ? palabra.toUpperCase() : palabra;
  });
}

/// Identificador estable de una materia dentro del periodo.
String claveEntrada(String materia, String carrera, String plan) {
  final String base = normalizarTexto('$materia $carrera $plan')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return base;
}

/// Separa el horario en franjas. Acepta los formatos publicados:
/// - `8:00 a 10:00 y 14:00 a 16:00`
/// - `11:00-13:00hrs a 17:00-19:00hrs`
/// - `8:00 a 10:00` (una sola opción)
///
/// Toma las horas en orden y las agrupa de dos en dos (inicio, fin). Devuelve
/// una lista vacía si el número de horas es impar o alguna franja no tiene
/// sentido (fin antes del inicio).
List<FranjaHoraria> parsearHorario(String texto) {
  final List<int> horas = RegExp(r'(\d{1,2})\s*[:.]\s*(\d{2})')
      .allMatches(texto)
      .map((RegExpMatch m) =>
          int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!))
      .toList();
  if (horas.isEmpty || horas.length.isOdd) {
    return const <FranjaHoraria>[];
  }
  final List<FranjaHoraria> franjas = <FranjaHoraria>[];
  for (int i = 0; i < horas.length; i += 2) {
    final int inicio = horas[i];
    final int fin = horas[i + 1];
    if (inicio >= fin || fin > 24 * 60) {
      return const <FranjaHoraria>[];
    }
    franjas.add(FranjaHoraria(inicio, fin));
  }
  return franjas;
}

/// Resultado de interpretar el campo de salón.
class SalonInterpretado {
  const SalonInterpretado({required this.actual, required this.anterior});

  /// Salón vigente.
  final String actual;

  /// Salón anterior si se anunció un cambio; vacío si no.
  final String anterior;
}

/// Interpreta cambios como `4113-->CAMBIA A 2105/LS2` (también `->`, `=>` y
/// mayúsculas/minúsculas). Rangos y combinaciones (`1203-1204`,
/// `1111 y 1112`) se conservan tal cual.
SalonInterpretado parsearSalon(String texto) {
  final String limpio = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  final RegExpMatch? cambio = RegExp(
    r'^(.*?)\s*[-=]+>\s*cambia\s+(?:a|al)\s*:?\s*(.+)$',
    caseSensitive: false,
  ).firstMatch(limpio);
  if (cambio != null) {
    return SalonInterpretado(
      actual: cambio.group(2)!.trim(),
      anterior: cambio.group(1)!.trim(),
    );
  }
  return SalonInterpretado(actual: limpio, anterior: '');
}

const Map<String, int> _meses = <String, int>{
  'ene': 1,
  'feb': 2,
  'mar': 3,
  'abr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'ago': 8,
  'sep': 9,
  'set': 9,
  'oct': 10,
  'nov': 11,
  'dic': 12,
};

/// Lee fechas como `28 de ago de 2026` o `28 de agosto de 2026`.
/// Devuelve `null` si no reconoce el formato.
DateTime? parsearFecha(String texto) {
  final RegExpMatch? m = RegExp(
    r'(\d{1,2})\s+de\s+([a-z]+)\.?\s+(?:de\s+|del\s+)?(\d{4})',
  ).firstMatch(normalizarTexto(texto));
  if (m == null) {
    return null;
  }
  final String mes = m.group(2)!;
  final int? numeroMes = mes.length < 3 ? null : _meses[mes.substring(0, 3)];
  final int dia = int.parse(m.group(1)!);
  if (numeroMes == null || dia < 1 || dia > 31) {
    return null;
  }
  return DateTime(int.parse(m.group(3)!), numeroMes, dia);
}

/// Periodo y tipo a partir del encabezado, p. ej.
/// `ETS Fuera de Calendario / Sem. 2026-2` o `ETS Ordinario - Sem. 20262`.
({String periodo, TipoPeriodo tipo}) parsearTitulo(String titulo) {
  final String n = normalizarTexto(titulo);
  final TipoPeriodo tipo = n.contains('fuera') || n.contains('especial')
      ? TipoPeriodo.especial
      : TipoPeriodo.ordinario;
  final RegExpMatch? m = RegExp(r'sem\.?\s*(\d{4})\s*-?\s*(\d)').firstMatch(n);
  return (
    periodo: m == null ? '' : '${m.group(1)}-${m.group(2)}',
    tipo: tipo,
  );
}

/// Convierte un enlace relativo en absoluto y quita el parámetro `be`, que
/// la página cambia en cada carga (si se conservara, cada ejecución del
/// scraper vería un "cambio" falso).
String limpiarUrl(String href, Uri base) {
  final String recortado = href.trim();
  if (recortado.isEmpty) {
    return '';
  }
  final Uri? relativa = Uri.tryParse(recortado);
  if (relativa == null) {
    return '';
  }
  final Uri absoluta = base.resolveUri(relativa);
  if (!absoluta.queryParameters.containsKey('be')) {
    return absoluta.toString();
  }
  final Map<String, String> resto =
      Map<String, String>.of(absoluta.queryParameters)..remove('be');
  if (resto.isNotEmpty) {
    return absoluta.replace(queryParameters: resto).toString();
  }
  // `Uri.replace(queryParameters: null)` conserva la consulta original, así
  // que sin otros parámetros se arma la dirección sin `?`.
  return Uri(
    scheme: absoluta.scheme,
    userInfo: absoluta.userInfo,
    host: absoluta.host,
    port: absoluta.hasPort ? absoluta.port : null,
    path: absoluta.path,
    fragment: absoluta.hasFragment ? absoluta.fragment : null,
  ).toString();
}

/// Devuelve el correo si tiene forma válida; si no, cadena vacía.
String validarCorreo(String texto) {
  final String limpio = texto.trim();
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(limpio) ? limpio : '';
}

/// `true` si la nota dice que se requiere proyecto, `false` si dice que no,
/// `null` si no lo menciona.
bool? detectarRequiereProyecto(String nota) {
  final String n = normalizarTexto(nota);
  if (!n.contains('proyecto')) {
    return null;
  }
  if (RegExp(
    r'(no\s+(se\s+)?(requiere|requieren|necesita|hay|habra|lleva)\s+(de\s+)?(un\s+|el\s+)?proyecto)|(sin\s+proyecto)',
  ).hasMatch(n)) {
    return false;
  }
  if (RegExp(
    r'(requiere(n)?\s+(de\s+)?(un\s+|el\s+)?proyecto)|(examen[\s-]+proyecto)|(proyecto[\s-]+examen)|(entregar\s+(el\s+|un\s+)?proyecto)',
  ).hasMatch(n)) {
    return true;
  }
  return null;
}

/// `true` si la nota pide enviar un correo, p. ej. "deberá enviar
/// inmediatamente un correo electrónico a ...".
bool detectarRequiereCorreo(String nota) {
  final String n = normalizarTexto(nota);
  return RegExp(
    r'(enviar|envia|enviaran|mandar|manda|escribir|escribe)\b.{0,60}\b(correo|e-?mail)',
  ).hasMatch(n);
}
