/// **Ubicación del salón (F3.3).** Traduce el código del salón que publica
/// la ESCOM a edificio y piso.
///
/// Convención confirmada por el usuario: **Edificio-Piso-Salón**. En `3212`
/// el primer dígito es el edificio (1 a 4), el segundo el piso (0 = planta
/// baja, 1 o 2) y los dos últimos el número de salón. Ejemplos de la página
/// oficial: `2005`, `2105/LS2` (laboratorio), `1203-1204` (dos salones),
/// `1111 y 1112`, `3007 (Lab Digitales 1)`.
class UbicacionSalon {
  const UbicacionSalon({
    required this.edificio,
    required this.piso,
    required this.salones,
    this.laboratorio = '',
  });

  /// Número de edificio (1 a 4).
  final int edificio;

  /// Piso: 0 = planta baja.
  final int piso;

  /// Números de salón en ese piso (uno o varios si es un rango).
  final List<int> salones;

  /// Nombre del laboratorio si el código lo trae (`LS2`, `Lab Digitales 1`).
  final String laboratorio;

  String get etiquetaPiso => piso == 0 ? 'Planta baja' : 'Piso $piso';

  /// "Salón 12", "Salones 03 y 04" o "Salones 02 a 05".
  String get etiquetaSalones {
    String dos(int n) => n.toString().padLeft(2, '0');
    if (salones.length == 1) return 'Salón ${dos(salones.first)}';
    if (salones.length == 2) {
      return 'Salones ${dos(salones.first)} y ${dos(salones.last)}';
    }
    return 'Salones ${dos(salones.first)} a ${dos(salones.last)}';
  }

  /// Texto completo: "Edificio 3 · Piso 2 · Salón 12 · Lab. LS2".
  String get descripcion => <String>[
        'Edificio $edificio',
        etiquetaPiso,
        etiquetaSalones,
        if (laboratorio.isNotEmpty) laboratorio,
      ].join(' · ');

  @override
  bool operator ==(Object other) =>
      other is UbicacionSalon &&
      other.edificio == edificio &&
      other.piso == piso &&
      other.laboratorio == laboratorio &&
      other.salones.length == salones.length &&
      List<int>.generate(salones.length, (int i) => i)
          .every((int i) => other.salones[i] == salones[i]);

  @override
  int get hashCode => Object.hash(edificio, piso, laboratorio, Object.hashAll(salones));

  @override
  String toString() => 'UbicacionSalon($descripcion)';
}

/// Edificios y pisos que tiene la ESCOM (para el esquema).
const int edificiosEscom = 4;
const int pisosEscom = 3;

/// Un rango más largo que esto se considera un error de captura y solo se
/// usan sus extremos.
const int _rangoMaximo = 8;

final RegExp _codigo = RegExp(r'(?<!\d)([1-4])([0-2])(\d{2})(?!\d)');
final RegExp _formatoSemilla =
    RegExp(r'edificio\s*([1-4])\D+([0-2])(\d{2})(?!\d)', caseSensitive: false);

/// Interpreta el texto del salón. Devuelve `null` si no trae un código que
/// siga la convención (p. ej. "Por asignar"): entonces no se muestra esquema.
UbicacionSalon? interpretarSalon(String texto) {
  final String limpio = texto.trim();
  if (limpio.isEmpty) return null;

  // Datos de ejemplo de la app: "Edificio 1 · Salón 002".
  final RegExpMatch? semilla = _formatoSemilla.firstMatch(limpio);
  if (semilla != null) {
    return UbicacionSalon(
      edificio: int.parse(semilla.group(1)!),
      piso: int.parse(semilla.group(2)!),
      salones: <int>[int.parse(semilla.group(3)!)],
      laboratorio: _laboratorio(limpio),
    );
  }

  final List<RegExpMatch> codigos = _codigo.allMatches(limpio).toList();
  if (codigos.isEmpty) return null;

  final RegExpMatch primero = codigos.first;
  final int edificio = int.parse(primero.group(1)!);
  final int piso = int.parse(primero.group(2)!);
  // Solo se juntan los salones del mismo edificio y piso.
  final List<int> numeros = <int>[
    for (final RegExpMatch m in codigos)
      if (int.parse(m.group(1)!) == edificio && int.parse(m.group(2)!) == piso)
        int.parse(m.group(3)!),
  ];

  List<int> salones = numeros.toSet().toList()..sort();
  // "1202-1205" es un rango: incluye los salones de en medio.
  final bool esRango = codigos.length == 2 &&
      limpio.substring(codigos[0].end, codigos[1].start).trim() == '-';
  if (esRango && salones.length == 2) {
    final int desde = salones.first;
    final int hasta = salones.last;
    if (hasta - desde < _rangoMaximo) {
      salones = <int>[for (int n = desde; n <= hasta; n++) n];
    }
  }

  return UbicacionSalon(
    edificio: edificio,
    piso: piso,
    salones: salones,
    laboratorio: _laboratorio(limpio),
  );
}

/// Laboratorio indicado después de una diagonal (`2105/LS2`) o entre
/// paréntesis (`3007 (Lab Digitales 1)`).
String _laboratorio(String texto) {
  final RegExpMatch? parentesis = RegExp(r'\(([^)]+)\)').firstMatch(texto);
  if (parentesis != null) return parentesis.group(1)!.trim();
  final RegExpMatch? diagonal = RegExp(r'/\s*([A-Za-z][A-Za-z0-9 ]*)').firstMatch(texto);
  if (diagonal != null) return 'Lab. ${diagonal.group(1)!.trim()}';
  return '';
}
