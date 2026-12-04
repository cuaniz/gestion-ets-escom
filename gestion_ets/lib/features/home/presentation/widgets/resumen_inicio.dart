import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../agenda/domain/resumen_mis_ets.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../../exams/presentation/widgets/material_profesor.dart';

/// Guía de primeros pasos que se muestra cuando aún no hay ETS en *Mis ETS*.
class PrimerosPasos extends StatelessWidget {
  const PrimerosPasos({super.key, this.onIrABuscar, this.onIrAGuia});

  final VoidCallback? onIrABuscar;
  final VoidCallback? onIrAGuia;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;

    Widget paso(int numero, String titulo, String detalle) {
      return ListTile(
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: esquema.primaryContainer,
          child: Text(
            '$numero',
            style: TextStyle(
              color: esquema.onPrimaryContainer,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        title:
            Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(detalle),
      );
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            paso(1, 'Busca tu materia',
                'Por nombre, carrera o semestre, y elige el horario que te acomode.'),
            paso(2, 'Agrégala a Mis ETS',
                'Te recordamos antes del examen y la ponemos en el calendario del teléfono.'),
            paso(3, 'Sigue tu trámite',
                'Pago, inscripción y comprobante: aquí verás qué te falta.'),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  if (onIrABuscar != null)
                    FilledButton.icon(
                      onPressed: onIrABuscar,
                      icon: const Icon(Icons.search_rounded),
                      label: const Text('Buscar mis materias'),
                    ),
                  if (onIrAGuia != null)
                    OutlinedButton.icon(
                      onPressed: onIrAGuia,
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('¿Cómo inscribirme?'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta con el **próximo ETS** del alumno (fecha, hora y salón).
class TarjetaProximoEts extends StatelessWidget {
  const TarjetaProximoEts({
    super.key,
    required this.resumen,
    required this.onAbrirDetalle,
  });

  final ResumenMisEts resumen;
  final ValueChanged<Examen> onAbrirDetalle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    final Examen? proximo = resumen.proximo;

    if (proximo == null) {
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          leading:
              Icon(Icons.task_alt_rounded, color: esquema.primary, size: 32),
          title: const Text(
            'Terminaste tus ETS',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: const Text(
            'Abre cada examen de tu agenda para registrar tu calificación.',
          ),
        ),
      );
    }

    final DateTime fin = proximo.fecha
        .add(const Duration(hours: AppConstants.duracionExamenHoras));

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      color: esquema.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onAbrirDetalle(proximo),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'Tu próximo ETS',
                    style: texto.labelLarge?.copyWith(
                      color: esquema.onPrimaryContainer,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: esquema.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: CuentaRegresivaEts(
                      fecha: proximo.fecha,
                      estilo: TextStyle(
                        color: esquema.onPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                proximo.unidadAprendizaje,
                style: texto.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: esquema.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 6),
              _fila(
                context,
                Icons.event_rounded,
                '${_capitalizar(DateFormatter.fechaLarga(proximo.fecha))} · '
                '${DateFormatter.hora(proximo.fecha)}–${DateFormatter.hora(fin)} h',
              ),
              const SizedBox(height: 2),
              _fila(context, Icons.meeting_room_outlined, proximo.salonNombre),
              const SizedBox(height: 10),
              ResumenMaterialProfesor(examen: proximo),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fila(BuildContext context, IconData icono, String texto) {
    final Color color = Theme.of(context).colorScheme.onPrimaryContainer;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icono, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(texto, style: TextStyle(color: color)),
        ),
      ],
    );
  }

  static String _capitalizar(String texto) =>
      texto.isEmpty ? texto : '${texto[0].toUpperCase()}${texto.substring(1)}';
}

/// Fila de datos clave de *Mis ETS*: cantidad, pago compactado e inscritos.
class DatosClaveMisEts extends StatelessWidget {
  const DatosClaveMisEts({super.key, required this.resumen});

  final ResumenMisEts resumen;

  @override
  Widget build(BuildContext context) {
    final int total = resumen.examenes.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: <Widget>[
          _Dato(
            icono: Icons.event_note_outlined,
            valor: '$total',
            etiqueta: 'ETS',
          ),
          const SizedBox(width: 8),
          _Dato(
            icono: Icons.payments_outlined,
            valor: CalculadoraEts.formatearPesos(resumen.totalPago),
            etiqueta: 'Pago compactado',
          ),
          const SizedBox(width: 8),
          _Dato(
            icono: Icons.how_to_reg_outlined,
            valor: '${resumen.registradosEnSaes}/$total',
            etiqueta: 'Inscritos',
            progreso: total == 0 ? 0 : resumen.registradosEnSaes / total,
          ),
        ],
      ),
    );
  }
}

/// Dato clave del resumen (cantidad, pago, avance) en una tarjeta pequeña.
class _Dato extends StatelessWidget {
  const _Dato({
    required this.icono,
    required this.valor,
    required this.etiqueta,
    this.progreso,
  });

  final IconData icono;
  final String valor;
  final String etiqueta;
  final double? progreso;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icono, size: 18, color: esquema.primary),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  valor,
                  style:
                      texto.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                etiqueta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    texto.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
              ),
              if (progreso != null) ...<Widget>[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: progreso, minHeight: 4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Cuenta regresiva al inicio de un examen que se actualiza sola cada
/// 30 segundos (`Faltan 2 d 5 h`, `Faltan 40 min`, `En curso`).
class CuentaRegresivaEts extends StatefulWidget {
  const CuentaRegresivaEts({
    super.key,
    required this.fecha,
    this.estilo,
    this.reloj = DateTime.now,
  });

  final DateTime fecha;
  final TextStyle? estilo;
  final DateTime Function() reloj;

  @override
  State<CuentaRegresivaEts> createState() => _CuentaRegresivaEtsState();
}

class _CuentaRegresivaEtsState extends State<CuentaRegresivaEts> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      textoCuentaRegresiva(widget.fecha.difference(widget.reloj())),
      style: widget.estilo,
    );
  }
}
