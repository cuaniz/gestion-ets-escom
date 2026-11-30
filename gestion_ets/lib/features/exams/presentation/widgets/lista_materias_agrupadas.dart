import 'package:flutter/material.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/examen.dart';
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

/// Resultados del buscador: **una tarjeta por materia** con sus horarios
/// (matutino / vespertino) como opciones; cada opción abre su detalle.
class ListaMateriasAgrupadas extends StatelessWidget {
  const ListaMateriasAgrupadas({
    super.key,
    required this.materias,
    required this.onAbrirDetalle,
    this.enMisEts = const <String>{},
  });

  final List<MateriaOfertada> materias;
  final ValueChanged<Examen> onAbrirDetalle;
  final Set<String> enMisEts;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (final MateriaOfertada materia in materias)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _TarjetaMateria(
              materia: materia,
              enMisEts: enMisEts,
              onAbrirDetalle: onAbrirDetalle,
            ),
          ),
      ],
    );
  }
}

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
                        style: texto.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${materia.semestre}.º semestre · ${materia.carreraNombre}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texto.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                      ),
                      if (primera.academia.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          primera.academia,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: texto.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
                        ),
                      ],
                      const SizedBox(height: 10),
                      ResumenMaterialProfesor.deVarios(examenes: materia.opciones),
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
              style: texto.labelMedium?.copyWith(color: esquema.onSurfaceVariant),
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
        '${examen.salonNombre} · ${examen.profesorEvaluador}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: enMisEts
          ? Tooltip(
              message: 'Ya está en Mis ETS',
              child: Icon(Icons.event_available_rounded, color: esquema.primary),
            )
          : Icon(Icons.chevron_right_rounded, color: esquema.outline),
      onTap: onTap,
    );
  }
}
