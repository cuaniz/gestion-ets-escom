/// Tipo de una fecha clave de un aviso (alimenta los recordatorios).
enum TipoFechaClave {
  inscripcion('Inscripción'),
  aplicacion('Aplicación'),
  resultados('Resultados'),
  otra('Otra');

  const TipoFechaClave(this.etiqueta);

  final String etiqueta;

  static TipoFechaClave desdeNombre(String? nombre) => TipoFechaClave.values
      .firstWhere((TipoFechaClave t) => t.name == nombre,
          orElse: () => TipoFechaClave.otra);
}

/// Una fecha importante dentro de un aviso, p. ej. "Inicio de inscripción".
class FechaClave {
  const FechaClave({
    required this.tipo,
    required this.fecha,
    this.descripcion = '',
  });

  final TipoFechaClave tipo;

  /// Día (sin hora).
  final DateTime fecha;
  final String descripcion;

  String get titulo => descripcion.isEmpty ? tipo.etiqueta : descripcion;

  @override
  bool operator ==(Object other) =>
      other is FechaClave &&
      other.tipo == tipo &&
      other.fecha == fecha &&
      other.descripcion == descripcion;

  @override
  int get hashCode => Object.hash(tipo, fecha, descripcion);
}

/// Un aviso oficial del tablón (los publica el administrador; la fuente
/// original suele ser Facebook o X de ESCOM).
class Aviso {
  const Aviso({
    this.id = '',
    required this.titulo,
    required this.texto,
    required this.fecha,
    this.enlace = '',
    this.fijado = false,
    this.fechasClave = const <FechaClave>[],
  });

  /// Vacío en un aviso nuevo (todavía sin guardar).
  final String id;
  final String titulo;
  final String texto;

  /// Fecha de publicación.
  final DateTime fecha;

  /// Enlace a la publicación original (Facebook, X, página de ESCOM).
  final String enlace;

  /// Los avisos fijados aparecen arriba.
  final bool fijado;
  final List<FechaClave> fechasClave;

  bool get esNuevo => id.isEmpty;

  Aviso copyWith({
    String? id,
    String? titulo,
    String? texto,
    DateTime? fecha,
    String? enlace,
    bool? fijado,
    List<FechaClave>? fechasClave,
  }) =>
      Aviso(
        id: id ?? this.id,
        titulo: titulo ?? this.titulo,
        texto: texto ?? this.texto,
        fecha: fecha ?? this.fecha,
        enlace: enlace ?? this.enlace,
        fijado: fijado ?? this.fijado,
        fechasClave: fechasClave ?? this.fechasClave,
      );
}

/// Máximos que también revisan las reglas de Firestore.
const int maximoTituloAviso = 200;
const int maximoTextoAviso = 5000;
const int maximoFechasClave = 10;

/// Fijados primero; dentro de cada grupo, el más reciente arriba.
List<Aviso> ordenarAvisos(Iterable<Aviso> avisos) => avisos.toList()
  ..sort((Aviso a, Aviso b) {
    if (a.fijado != b.fijado) {
      return a.fijado ? -1 : 1;
    }
    return b.fecha.compareTo(a.fecha);
  });

/// Devuelve el primer problema del aviso o `null` si se puede guardar.
String? validarAviso(Aviso a) {
  if (a.titulo.trim().isEmpty) {
    return 'El aviso necesita un título';
  }
  if (a.titulo.length > maximoTituloAviso) {
    return 'El título es muy largo (máximo $maximoTituloAviso caracteres)';
  }
  if (a.texto.length > maximoTextoAviso) {
    return 'El texto es muy largo (máximo $maximoTextoAviso caracteres)';
  }
  final String enlace = a.enlace.trim();
  if (enlace.isNotEmpty &&
      !(enlace.startsWith('https://') || enlace.startsWith('http://'))) {
    return 'El enlace debe empezar con https://';
  }
  if (a.fechasClave.length > maximoFechasClave) {
    return 'Máximo $maximoFechasClave fechas clave por aviso';
  }
  return null;
}
