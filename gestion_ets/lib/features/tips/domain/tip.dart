/// **Tips por materia (F3.1).** Consejos que escriben los alumnos sobre una
/// materia ("estudia los ejercicios de la guía", "el profe pide proyecto",
/// etc.).
///
/// - Se ligan al **nombre de la materia** (ver [claveMateria]), así se
///   comparten entre carreras, planes y periodos.
/// - Son **anónimos** para los demás alumnos: solo se guarda el `uid` del
///   autor para que pueda borrarlo y para que el administrador modere.
/// - Cada cuenta puede marcar un tip como **útil** (y quitarlo) y
///   **reportarlo** una vez. Con [umbralReportes] reportes se oculta solo,
///   hasta que el administrador lo revise.
class Tip {
  const Tip({
    required this.id,
    required this.materiaClave,
    required this.materia,
    required this.texto,
    required this.autor,
    required this.creadoEn,
    this.votantes = const <String>[],
    this.reportantes = const <String>[],
    this.oculto = false,
    this.revisado = false,
  });

  final String id;

  /// Nombre de la materia normalizado (ver [claveMateria]).
  final String materiaClave;

  /// Nombre de la materia tal como se muestra.
  final String materia;
  final String texto;

  /// `uid` de la cuenta que lo escribió (no se muestra a los alumnos).
  final String autor;
  final DateTime creadoEn;

  /// Cuentas que lo marcaron como útil.
  final List<String> votantes;

  /// Cuentas que lo reportaron.
  final List<String> reportantes;

  /// Oculto para los alumnos (por reportes o por el administrador).
  final bool oculto;

  /// El administrador ya lo revisó y lo dejó visible: los reportes nuevos ya
  /// no lo ocultan solos.
  final bool revisado;

  int get utiles => votantes.length;
  int get reportes => reportantes.length;

  bool esDe(String? uid) => uid != null && autor == uid;
  bool votadoPor(String? uid) => uid != null && votantes.contains(uid);
  bool reportadoPor(String? uid) => uid != null && reportantes.contains(uid);

  Tip copyWith({
    List<String>? votantes,
    List<String>? reportantes,
    bool? oculto,
    bool? revisado,
  }) =>
      Tip(
        id: id,
        materiaClave: materiaClave,
        materia: materia,
        texto: texto,
        autor: autor,
        creadoEn: creadoEn,
        votantes: votantes ?? this.votantes,
        reportantes: reportantes ?? this.reportantes,
        oculto: oculto ?? this.oculto,
        revisado: revisado ?? this.revisado,
      );
}

/// Reportes de cuentas distintas con los que un tip se oculta solo.
/// Debe coincidir con `firestore.rules` (función `ocultoTrasReporte`).
const int umbralReportes = 3;

/// Largo mínimo y máximo del texto de un tip (también en `firestore.rules`).
const int largoMinimoTip = 10;
const int largoMaximoTip = 1000;

/// Clave con la que se agrupan los tips de una materia: el nombre en
/// minúsculas, sin acentos y con un solo espacio entre palabras. Así
/// "Cálculo  Aplicado" y "calculo aplicado" comparten tips.
String claveMateria(String nombre) {
  const Map<String, String> sinAcento = <String, String>{
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', //
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', //
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', //
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', //
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', //
    'ñ': 'n',
  };
  final StringBuffer salida = StringBuffer();
  for (final int unidad in nombre.toLowerCase().runes) {
    final String c = String.fromCharCode(unidad);
    salida.write(sinAcento[c] ?? c);
  }
  return salida.toString().trim().split(RegExp(r'\s+')).join(' ');
}

/// Mensaje de error del texto de un tip, o `null` si es válido.
String? validarTextoTip(String texto) {
  final int largo = texto.trim().length;
  if (largo < largoMinimoTip) {
    return 'Escribe al menos $largoMinimoTip caracteres';
  }
  if (largo > largoMaximoTip) {
    return 'El tip no puede pasar de $largoMaximoTip caracteres';
  }
  return null;
}

/// `true` si, después de un reporte que deja [reportes] reportes, el tip
/// debe quedar oculto. Uno revisado por el administrador ya no se oculta
/// solo.
bool ocultoTrasReporte({
  required bool ocultoAntes,
  required bool revisado,
  required int reportes,
}) =>
    ocultoAntes || (!revisado && reportes >= umbralReportes);

/// Orden para los alumnos: los más útiles primero y, si empatan, los más
/// recientes.
List<Tip> ordenarTips(Iterable<Tip> tips) => tips.toList()
  ..sort((Tip a, Tip b) {
    final int porUtiles = b.utiles.compareTo(a.utiles);
    return porUtiles != 0 ? porUtiles : b.creadoEn.compareTo(a.creadoEn);
  });

/// Orden para la moderación: primero los ocultos sin revisar, luego los
/// que tienen más reportes.
List<Tip> ordenarParaModerar(Iterable<Tip> tips) => tips.toList()
  ..sort((Tip a, Tip b) {
    int prioridad(Tip t) => t.oculto && !t.revisado ? 0 : 1;
    final int porPrioridad = prioridad(a).compareTo(prioridad(b));
    if (porPrioridad != 0) return porPrioridad;
    final int porReportes = b.reportes.compareTo(a.reportes);
    return porReportes != 0 ? porReportes : b.creadoEn.compareTo(a.creadoEn);
  });

/// Contrato para guardar y leer tips (Firestore; siempre en línea).
abstract interface class TipsRepository {
  /// `uid` de la cuenta con sesión en la nube, o `null` (invitado).
  String? get uidActual;

  /// Tips visibles de una materia, en el orden de [ordenarTips].
  Future<List<Tip>> tipsDeMateria(String materiaClave);

  /// Publica un tip de la cuenta actual. Lanza `ValidacionFailure` si el
  /// texto no es válido.
  Future<void> publicar({required String materia, required String texto});

  /// Marca o desmarca el tip como útil para la cuenta actual.
  Future<void> alternarUtil(Tip tip);

  /// Reporta el tip (una vez por cuenta); se oculta solo al llegar a
  /// [umbralReportes].
  Future<void> reportar(Tip tip);

  /// Borra el tip (su autor o el administrador).
  Future<void> eliminar(String id);

  /// Administrador: tips con al menos un reporte, en el orden de
  /// [ordenarParaModerar].
  Future<List<Tip>> reportados();

  /// Administrador: oculta o vuelve a mostrar un tip. Al mostrarlo queda
  /// como revisado.
  Future<void> moderar(String id, {required bool oculto});
}
