/// Modelos que produce el parser del calendario oficial de ETS.
library;

/// Tipo de periodo según el encabezado de la página.
enum TipoPeriodo {
  /// Periodos de enero y julio ("ETS Ordinario").
  ordinario,

  /// "ETS Fuera de Calendario" o especial.
  especial,
}

/// Un horario de aplicación, en minutos desde la medianoche.
///
/// La página publica normalmente dos opciones por materia (una matutina y
/// otra vespertina), por ejemplo `8:00 a 10:00 y 14:00 a 16:00`.
class FranjaHoraria {
  const FranjaHoraria(this.inicioMinutos, this.finMinutos);

  final int inicioMinutos;
  final int finMinutos;

  /// Turno según la hora de inicio: antes de las 14:00 es matutino.
  bool get esMatutina => inicioMinutos < 14 * 60;

  String get inicioTexto => _hhmm(inicioMinutos);
  String get finTexto => _hhmm(finMinutos);

  static String _hhmm(int minutos) =>
      '${minutos ~/ 60}:${(minutos % 60).toString().padLeft(2, '0')}';

  Map<String, Object> aJson() => <String, Object>{
        'inicio': inicioMinutos,
        'fin': finMinutos,
      };

  @override
  bool operator ==(Object other) =>
      other is FranjaHoraria &&
      other.inicioMinutos == inicioMinutos &&
      other.finMinutos == finMinutos;

  @override
  int get hashCode => Object.hash(inicioMinutos, finMinutos);

  @override
  String toString() => '$inicioTexto–$finTexto';
}

/// Una materia del calendario, con sus campos ya separados y normalizados.
class EntradaEts {
  const EntradaEts({
    required this.clave,
    required this.materia,
    required this.carrera,
    required this.plan,
    required this.tipoPeriodo,
    required this.fecha,
    required this.franjas,
    required this.horarioTexto,
    required this.coordinador,
    required this.correo,
    required this.salonTexto,
    required this.salon,
    required this.salonAnterior,
    required this.proyectoUrl,
    required this.guiaUrl,
    required this.nota,
    required this.enlacesNota,
    required this.requiereProyecto,
    required this.requiereCorreo,
  });

  /// Identificador estable dentro del periodo: materia + carrera + plan,
  /// normalizados (sin acentos, en minúsculas). Sirve para comparar una
  /// ejecución del scraper con la anterior.
  final String clave;

  final String materia;

  /// Clave de la carrera tal como aparece: `ISC`, `IIA` o `LCD`.
  final String carrera;

  /// Plan de estudios, p. ej. `2020`.
  final String plan;

  /// Tomado del encabezado de la sección donde aparece la materia.
  final TipoPeriodo tipoPeriodo;

  /// Día del examen (sin hora). `null` si no se pudo leer.
  final DateTime? fecha;

  /// Opciones de horario. Vacía si el formato no se reconoció.
  final List<FranjaHoraria> franjas;

  /// Texto original del horario, para mostrarlo si no se pudo separar.
  final String horarioTexto;

  final String coordinador;

  /// Correo del coordinador; vacío si no viene o no es un correo válido.
  final String correo;

  /// Texto original del salón, p. ej. `4113-->CAMBIA A 2105/LS2`.
  final String salonTexto;

  /// Salón vigente (si hubo cambio, el nuevo).
  final String salon;

  /// Salón anterior cuando la página anuncia un cambio; vacío si no hay.
  final String salonAnterior;

  /// Enlaces absolutos, sin el parámetro `be` que cambia en cada carga.
  final String proyectoUrl;
  final String guiaUrl;

  /// Nota en texto plano (sin el HTML pegado desde Word u Outlook).
  final String nota;

  /// Enlaces que venían dentro de la nota.
  final List<String> enlacesNota;

  /// `true` si la nota dice que se requiere proyecto. `false` si dice
  /// explícitamente que no. `null` si no lo menciona.
  final bool? requiereProyecto;

  /// `true` si la nota pide enviar un correo (p. ej. para recibir el proyecto).
  final bool requiereCorreo;

  bool get huboCambioDeSalon => salonAnterior.isNotEmpty;

  Map<String, Object?> aJson() => <String, Object?>{
        'clave': clave,
        'materia': materia,
        'carrera': carrera,
        'plan': plan,
        'tipoPeriodo': tipoPeriodo.name,
        'fecha': fecha == null ? null : fechaIso(fecha!),
        'franjas': franjas.map((FranjaHoraria f) => f.aJson()).toList(),
        'horarioTexto': horarioTexto,
        'coordinador': coordinador,
        'correo': correo,
        'salonTexto': salonTexto,
        'salon': salon,
        'salonAnterior': salonAnterior,
        'proyectoUrl': proyectoUrl,
        'guiaUrl': guiaUrl,
        'nota': nota,
        'enlacesNota': enlacesNota,
        'requiereProyecto': requiereProyecto,
        'requiereCorreo': requiereCorreo,
      };

  /// Día en formato `AAAA-MM-DD`.
  static String fechaIso(DateTime f) => '${f.year.toString().padLeft(4, '0')}-'
      '${f.month.toString().padLeft(2, '0')}-'
      '${f.day.toString().padLeft(2, '0')}';
}

/// Resultado de leer la página completa.
class ResultadoParseo {
  const ResultadoParseo({
    required this.titulo,
    required this.periodo,
    required this.tipoPeriodo,
    required this.entradas,
    required this.advertencias,
  });

  /// Encabezado tal cual, p. ej. `ETS Fuera de Calendario / Sem. 2026-2`.
  final String titulo;

  /// Semestre normalizado, p. ej. `2026-2`. Vacío si no se encontró.
  final String periodo;

  final TipoPeriodo tipoPeriodo;

  final List<EntradaEts> entradas;

  /// Problemas no fatales (un horario o una fecha que no se pudo leer).
  final List<String> advertencias;
}

/// La página ya no tiene la estructura esperada. Quien llame al parser NO
/// debe sobrescribir los datos guardados cuando recibe esta excepción.
class FormatoNoReconocido implements Exception {
  const FormatoNoReconocido(this.mensaje);

  final String mensaje;

  @override
  String toString() => 'FormatoNoReconocido: $mensaje';
}
