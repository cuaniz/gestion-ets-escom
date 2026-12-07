import 'package:flutter/material.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/examen.dart';
import 'etiquetas_examen.dart';
import 'lista_resultados_examenes.dart';
import 'material_profesor.dart';

/// Una materia de la oferta con todas sus opciones de examen (normalmente un
/// horario matutino y uno vespertino).
class MateriaOfertada {
  const MateriaOfertada({
    required this.unidadAprendizaje,
    required this.carreraId,
    required this.carreraNombre,
    required this.semestre,
    required this.opciones,
  });

  final String unidadAprendizaje;
  final String carreraId;
  final String carreraNombre;
  final int semestre;

  /// Exámenes de la materia, ordenados por fecha y hora.
  final List<Examen> opciones;

  Examen get primera => opciones.first;

  /// `true` si todas las opciones caen el mismo día.
  bool get mismoDia => opciones.every(
        (Examen e) =>
            e.fecha.year == primera.fecha.year &&
            e.fecha.month == primera.fecha.month &&
            e.fecha.day == primera.fecha.day,
      );
}

/// Agrupa los exámenes por **materia y carrera** (la misma materia de otra
/// carrera es otro grupo). Conserva el orden de aparición de la primera
/// opción de cada materia y ordena sus opciones por fecha.
List<MateriaOfertada> agruparPorMateria(List<Examen> examenes) {
  final Map<String, List<Examen>> grupos = <String, List<Examen>>{};
  for (final Examen e in examenes) {
    final String clave =
        '${e.carreraId}|${e.unidadAprendizaje.trim().toLowerCase()}';
    grupos.putIfAbsent(clave, () => <Examen>[]).add(e);
  }
  return grupos.values.map((List<Examen> lista) {
    final List<Examen> ordenadas = List<Examen>.of(lista)
      ..sort((Examen a, Examen b) => a.fecha.compareTo(b.fecha));
    final Examen p = ordenadas.first;
    return MateriaOfertada(
      unidadAprendizaje: p.unidadAprendizaje,
      carreraId: p.carreraId,
      carreraNombre: p.carreraNombre,
      semestre: p.semestre,
      opciones: ordenadas,
    );
  }).toList();
}

/// Un día del calendario con las materias que se examinan ese día.
/// Las primeras [limite] materias en el orden en que se muestran (por
/// fecha). Sirve para limitar también la vista de tabla.
List<MateriaOfertada> primerasPorFecha(
  List<MateriaOfertada> materias,
  int limite,
) =>
    <MateriaOfertada>[
      for (final DiaDeExamenes dia in agruparPorFecha(materias))
        ...dia.materias,
    ].take(limite).toList();

class DiaDeExamenes {
  const DiaDeExamenes({required this.dia, required this.materias});

  /// Fecha sin hora.
  final DateTime dia;
  final List<MateriaOfertada> materias;
}

/// Agrupa las materias **por fecha** (el día de su primer horario), en orden
/// cronológico. Dentro de cada día, por hora y luego por nombre.
List<DiaDeExamenes> agruparPorFecha(List<MateriaOfertada> materias) {
  final Map<DateTime, List<MateriaOfertada>> dias =
      <DateTime, List<MateriaOfertada>>{};
  for (final MateriaOfertada m in materias) {
    final DateTime f = m.primera.fecha;
    dias
        .putIfAbsent(
            DateTime(f.year, f.month, f.day), () => <MateriaOfertada>[])
        .add(m);
  }
  final List<DateTime> orden = dias.keys.toList()..sort();
  return <DiaDeExamenes>[
    for (final DateTime dia in orden)
      DiaDeExamenes(
        dia: dia,
        materias: dias[dia]!
          ..sort((MateriaOfertada a, MateriaOfertada b) {
            final int porHora = a.primera.fecha.compareTo(b.primera.fecha);
            return porHora != 0
                ? porHora
                : a.unidadAprendizaje.compareTo(b.unidadAprendizaje);
          }),
      ),
  ];
}

/// Resultados del buscador **agrupados por fecha**: un encabezado por día y,
/// debajo, **una tarjeta por materia** con sus horarios (matutino /
/// vespertino) como opciones; cada opción abre su detalle.
class ListaMateriasAgrupadas extends StatelessWidget {
  const ListaMateriasAgrupadas({
    super.key,
    required this.materias,
    required this.onAbrirDetalle,
    this.enMisEts = const <String>{},
    this.limite,
  });

  final List<MateriaOfertada> materias;
  final ValueChanged<Examen> onAbrirDetalle;
  final Set<String> enMisEts;

  /// Cuántas materias mostrar (en orden de fecha); `null` = todas. Los
  /// encabezados de cada día siguen contando todas las del día.
  final int? limite;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    int restantes = limite ?? materias.length;
    final List<(DiaDeExamenes, List<MateriaOfertada>)> visibles =
        <(DiaDeExamenes, List<MateriaOfertada>)>[];
    for (final DiaDeExamenes dia in agruparPorFecha(materias)) {
      if (restantes <= 0) break;
      final List<MateriaOfertada> delDia =
          dia.materias.take(restantes).toList();
      restantes -= delDia.length;
      visibles.add((dia, delDia));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final (DiaDeExamenes dia, List<MateriaOfertada> delDia)
            in visibles) ...<Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: <Widget>[
                Icon(Icons.event_rounded, size: 18, color: esquema.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _capitalizar(DateFormatter.fechaLarga(dia.dia)),
                    style: texto.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: esquema.primary,
                    ),
                  ),
                ),
                Text(
                  '${dia.materias.length} '
                  '${dia.materias.length == 1 ? 'materia' : 'materias'}',
                  style: texto.labelMedium
                      ?.copyWith(color: esquema.onSurfaceVariant),
                ),
              ],
            ),
          ),
          for (final MateriaOfertada materia in delDia)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _TarjetaMateria(
                materia: materia,
                enMisEts: enMisEts,
                onAbrirDetalle: onAbrirDetalle,
              ),
            ),
        ],
      ],
    );
  }

  static String _capitalizar(String t) =>
      t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';
}

/// Texto bajo el nombre de la materia: semestre (si se conoce), carrera y
/// plan, p. ej. `4.º semestre · Ingeniería en Sistemas Computacionales ·
/// plan 2020`.
String descripcionMateria(Examen e) => <String>[
      if (e.tieneSemestre) '${e.semestre}.º semestre',
      e.carreraNombre,
      if (e.plan.isNotEmpty) 'plan ${e.plan}',
    ].join(' · ');

class _TarjetaMateria extends StatelessWidget {
  const _TarjetaMateria({
    required this.materia,
    required this.enMisEts,
    required this.onAbrirDetalle,
  });

  final MateriaOfertada materia;
  final Set<String> enMisEts;
  final ValueChanged<Examen> onAbrirDetalle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    final Examen primera = materia.primera;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                InsigniaFecha(fecha: primera.fecha),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        materia.unidadAprendizaje,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: texto.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        descripcionMateria(primera),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texto.bodySmall
                            ?.copyWith(color: esquema.onSurfaceVariant),
                      ),
                      if (primera.academia.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          primera.academia,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: texto.bodySmall
                              ?.copyWith(color: esquema.onSurfaceVariant),
                        ),
                      ],
                      const SizedBox(height: 10),
                      ResumenMaterialProfesor.deVarios(
                          examenes: materia.opciones),
                      if (avisosDe(materia.opciones).isNotEmpty) ...<Widget>[
                        const SizedBox(height: 6),
                        EtiquetasAvisoExamen(examenes: materia.opciones),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
            child: Text(
              materia.opciones.length == 1
                  ? 'Horario disponible'
                  : 'Elige un horario (${materia.opciones.length})',
              style:
                  texto.labelMedium?.copyWith(color: esquema.onSurfaceVariant),
            ),
          ),
          for (final Examen opcion in materia.opciones)
            _OpcionHorario(
              examen: opcion,
              mostrarFecha: !materia.mismoDia,
              enMisEts: enMisEts.contains(opcion.id),
              onTap: () => onAbrirDetalle(opcion),
            ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _OpcionHorario extends StatelessWidget {
  const _OpcionHorario({
    required this.examen,
    required this.mostrarFecha,
    required this.enMisEts,
    required this.onTap,
  });

  final Examen examen;
  final bool mostrarFecha;
  final bool enMisEts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final bool matutino = examen.turno == Turno.matutino;
    final String cuando = mostrarFecha
        ? '${DateFormatter.fechaCorta(examen.fecha)} · ${DateFormatter.hora(examen.fecha)} h'
        : '${DateFormatter.hora(examen.fecha)} h';

    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor:
            matutino ? esquema.primaryContainer : esquema.tertiaryContainer,
        child: Icon(
          matutino ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
          size: 16,
          color: matutino
              ? esquema.onPrimaryContainer
              : esquema.onTertiaryContainer,
        ),
      ),
      title: Text(
        '${examen.turno.etiqueta} · $cuando'
        '${examen.tipoPeriodo == TipoPeriodoEts.especial ? ' · Especial' : ''}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${examen.huboCambioDeSalon ? 'Salón ${examen.salonNombre} (antes ${examen.salonAnterior})' : examen.salonNombre}'
        ' · ${examen.profesorEvaluador}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: enMisEts
          ? Tooltip(
              message: 'Ya está en Mis ETS',
              child:
                  Icon(Icons.event_available_rounded, color: esquema.primary),
            )
          : Icon(Icons.chevron_right_rounded, color: esquema.outline),
      onTap: onTap,
    );
  }
}
