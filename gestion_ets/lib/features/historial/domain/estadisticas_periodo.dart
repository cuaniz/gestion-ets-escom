import '../../dashboard/domain/estadisticas_dashboard.dart' show ConteoPorEtiqueta;
import '../../exams/domain/entities/examen.dart';

/// **Historial de periodos** (F2.5): estadísticas de un periodo a partir de
/// sus exámenes. Lógica pura, sin Firebase, para poder probarla.

/// Una materia del periodo (la página publica normalmente dos horarios por
/// materia; aquí cuentan como una sola).
class MateriaDelPeriodo {
  const MateriaDelPeriodo({
    required this.materia,
    required this.carreraId,
    required this.coordinador,
    required this.pideProyecto,
    required this.pideCorreo,
  });

  final String materia;
  final String carreraId;
  final String coordinador;
  final bool pideProyecto;
  final bool pideCorreo;
}

class EstadisticasPeriodo {
  const EstadisticasPeriodo({
    required this.materias,
    required this.totalHorarios,
    required this.materiasPorCarrera,
    required this.coordinadoresFrecuentes,
  });

  /// Cuántos coordinadores se muestran como "frecuentes".
  static const int maximoCoordinadores = 10;

  factory EstadisticasPeriodo.calcular(List<Examen> examenes) {
    // Una materia = misma materia, carrera y plan.
    final Map<String, List<Examen>> porMateria = <String, List<Examen>>{};
    for (final Examen e in examenes) {
      porMateria
          .putIfAbsent(
            '${normalizarTexto(e.unidadAprendizaje)}|${e.carreraId}|${e.plan}',
            () => <Examen>[],
          )
          .add(e);
    }

    final List<MateriaDelPeriodo> materias = <MateriaDelPeriodo>[
      for (final List<Examen> horarios in porMateria.values)
        MateriaDelPeriodo(
          materia: horarios.first.unidadAprendizaje,
          carreraId: horarios.first.carreraId,
          coordinador: horarios
              .map((Examen e) => e.profesorEvaluador.trim())
              .firstWhere((String c) => c.isNotEmpty, orElse: () => ''),
          pideProyecto: horarios.any(
            (Examen e) => e.requiereProyecto ?? e.tieneProyecto,
          ),
          pideCorreo: horarios.any((Examen e) => e.requiereCorreo),
        ),
    ]..sort((MateriaDelPeriodo a, MateriaDelPeriodo b) =>
        normalizarTexto(a.materia).compareTo(normalizarTexto(b.materia)));

    final Map<String, int> porCarrera = <String, int>{};
    final Map<String, int> porCoordinador = <String, int>{};
    final Map<String, String> nombreCoordinador = <String, String>{};
    for (final MateriaDelPeriodo m in materias) {
      porCarrera.update(m.carreraId, (int v) => v + 1, ifAbsent: () => 1);
      if (m.coordinador.isNotEmpty) {
        // Se agrupa sin acentos ni mayúsculas, pero se muestra como vino.
        final String clave = normalizarTexto(m.coordinador);
        nombreCoordinador.putIfAbsent(clave, () => m.coordinador);
        porCoordinador.update(clave, (int v) => v + 1, ifAbsent: () => 1);
      }
    }

    return EstadisticasPeriodo(
      materias: materias,
      totalHorarios: examenes.length,
      materiasPorCarrera: _ordenar(porCarrera),
      coordinadoresFrecuentes: _ordenar(<String, int>{
        for (final MapEntry<String, int> e in porCoordinador.entries)
          nombreCoordinador[e.key]!: e.value,
      }).take(maximoCoordinadores).toList(),
    );
  }

  /// Materias distintas del periodo, en orden alfabético.
  final List<MateriaDelPeriodo> materias;

  /// Horarios publicados (matutino y vespertino cuentan por separado).
  final int totalHorarios;
  final List<ConteoPorEtiqueta> materiasPorCarrera;

  /// Coordinadores con más materias a su cargo (máximo 10).
  final List<ConteoPorEtiqueta> coordinadoresFrecuentes;

  List<MateriaDelPeriodo> get conProyecto =>
      materias.where((MateriaDelPeriodo m) => m.pideProyecto).toList();

  int get totalPidenCorreo =>
      materias.where((MateriaDelPeriodo m) => m.pideCorreo).length;

  /// Mayor a menor; con empate, por nombre.
  static List<ConteoPorEtiqueta> _ordenar(Map<String, int> conteos) =>
      conteos.entries
          .map((MapEntry<String, int> e) =>
              ConteoPorEtiqueta(etiqueta: e.key, total: e.value))
          .toList()
        ..sort((ConteoPorEtiqueta a, ConteoPorEtiqueta b) {
          final int porTotal = b.total.compareTo(a.total);
          return porTotal != 0 ? porTotal : a.etiqueta.compareTo(b.etiqueta);
        });
}

/// Minúsculas y sin acentos, para agrupar y buscar.
String normalizarTexto(String texto) {
  const String con = 'áàäâéèëêíìïîóòöôúùüûñ';
  const String sin = 'aaaaeeeeiiiioooouuuun';
  final StringBuffer b = StringBuffer();
  for (final String c in texto.toLowerCase().trim().split('')) {
    final int i = con.indexOf(c);
    b.write(i >= 0 ? sin[i] : c);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Exámenes cuya materia contiene [texto] (sin importar acentos ni
/// mayúsculas). Texto vacío = todos.
List<Examen> filtrarPorMateria(List<Examen> examenes, String texto) {
  final String buscado = normalizarTexto(texto);
  if (buscado.isEmpty) {
    return examenes;
  }
  return examenes
      .where((Examen e) => normalizarTexto(e.unidadAprendizaje).contains(buscado))
      .toList();
}
