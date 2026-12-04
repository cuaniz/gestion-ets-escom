import 'package:flutter/material.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../domain/entities/examen.dart';
import 'etiquetas_examen.dart';
import 'lista_materias_agrupadas.dart' show descripcionMateria;

/// Tarjeta principal del detalle de un ETS: tipo de periodo, materia,
/// carrera, fecha, horario, salón, profesor, academia e indicaciones.
/// Si el ETS está en *Mis ETS*, [pasoSeguimiento] muestra el avance del
/// trámite como un chip.
class TarjetaInfoExamen extends StatelessWidget {
  const TarjetaInfoExamen({
    super.key,
    required this.examen,
    required this.horarioCompleto,
    this.pasoSeguimiento,
  });

  final Examen examen;
  final String horarioCompleto;
  final PasoTramiteEts? pasoSeguimiento;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                Chip(
                  label: Text('ETS ${examen.tipoPeriodo.etiqueta}'),
                  visualDensity: VisualDensity.compact,
                ),
                if (pasoSeguimiento != null)
                  Chip(
                    avatar: Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: esquema.primary,
                    ),
                    label: Text(pasoSeguimiento!.etiqueta),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              examen.unidadAprendizaje,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              descripcionMateria(examen),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: esquema.onSurfaceVariant,
                  ),
            ),
            if (avisosDe(<Examen>[examen]).isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              EtiquetasAvisoExamen(examenes: <Examen>[examen]),
            ],
            const Divider(height: 28),
            _filaInfo(
              context,
              Icons.event_rounded,
              'Fecha',
              DateFormatter.fechaLarga(examen.fecha),
            ),
            _filaInfo(
              context,
              Icons.schedule_rounded,
              'Horario (duración 2 h)',
              horarioCompleto,
            ),
            _filaInfo(
              context,
              Icons.meeting_room_rounded,
              'Salón / Laboratorio',
              examen.huboCambioDeSalon
                  ? '${examen.salonNombre} (cambió; antes ${examen.salonAnterior})'
                  : examen.salonNombre,
            ),
            _filaInfo(
              context,
              Icons.person_rounded,
              'Coordinador',
              examen.profesorEvaluador,
            ),
            if (examen.coordinadorCorreo.isNotEmpty)
              _filaInfo(
                context,
                Icons.alternate_email_rounded,
                'Correo del coordinador',
                examen.coordinadorCorreo,
              ),
            if (examen.periodo.isNotEmpty)
              _filaInfo(
                context,
                Icons.date_range_rounded,
                'Periodo',
                examen.periodo,
              ),
            if (examen.academia.isNotEmpty)
              _filaInfo(
                context,
                Icons.account_balance_rounded,
                'Academia',
                examen.academia,
              ),
            if (examen.indicaciones.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: esquema.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: esquema.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        examen.indicaciones,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _filaInfo(
    BuildContext context,
    IconData icono,
    String etiqueta,
    String valor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icono, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(etiqueta, style: Theme.of(context).textTheme.labelMedium),
                Text(valor, style: Theme.of(context).textTheme.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
