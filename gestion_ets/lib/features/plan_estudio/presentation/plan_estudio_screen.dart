import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/launcher_helper.dart';
import '../../../core/widgets/error_view.dart';
import '../../exams/domain/entities/examen.dart';
import '../domain/plan_estudio.dart';
import 'plan_estudio_provider.dart';

/// **Plan de estudio** de un ETS (F2.3): el alumno captura los temas de la
/// guía y la app los reparte entre los días que faltan. Al palomear se ve el
/// avance; si se atrasa, lo pendiente se reacomoda en los días que quedan.
class PlanEstudioScreen extends ConsumerWidget {
  const PlanEstudioScreen({
    super.key,
    required this.examen,
    this.reloj = DateTime.now,
  });

  final Examen examen;

  /// Hora actual (se cambia en las pruebas).
  final DateTime Function() reloj;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime ahora = reloj();
    final PlanEstudio plan = ref.watch(planesEstudioProvider)[examen.id] ??
        PlanEstudio(examenId: examen.id, creadoEn: ahora);
    final Map<DateTime, List<TemaEstudio>> reparto =
        repartirTemas(plan, ahora, examen.fecha);
    final bool yaPaso = !examen.fecha.isAfter(ahora);
    final List<TemaEstudio> estudiados =
        plan.temas.where((TemaEstudio t) => t.estudiado).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Plan de estudio')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _capturarTemas(context, ref),
        icon: const Icon(Icons.playlist_add_rounded),
        label: const Text('Agregar temas'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: <Widget>[
          _encabezado(context, plan, ahora),
          if (examen.tieneGuia) ...<Widget>[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _abrirGuia(context),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Abrir la guía oficial'),
            ),
          ],
          if (plan.temas.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Abre la guía de la materia y copia sus temas con "Agregar '
                'temas" (uno por renglón). La app los reparte entre los días '
                'que faltan para tu examen.',
                textAlign: TextAlign.center,
              ),
            ),
          if (yaPaso && plan.temas.isNotEmpty)
            _aviso(context, Icons.event_busy_rounded,
                'El examen ya pasó. Aquí queda tu avance.'),
          if (vaAtrasado(plan, ahora, examen.fecha))
            _aviso(
              context,
              Icons.update_rounded,
              'Vas atrasado: deberías llevar '
              '${temasEsperados(plan, ahora, examen.fecha)} temas. Reacomodamos '
              'los ${plan.pendientes.length} pendientes en los '
              '${diasDeEstudio(ahora, examen.fecha).length} días que quedan.',
              error: true,
            ),
          for (final MapEntry<DateTime, List<TemaEstudio>> dia
              in reparto.entries) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
              child: Text(
                _nombreDia(dia.key, ahora),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
            ),
            for (final TemaEstudio t in dia.value) _tema(context, ref, t),
          ],
          if (estudiados.isNotEmpty)
            Card(
              margin: const EdgeInsets.only(top: 16),
              child: ExpansionTile(
                leading: const Icon(Icons.task_alt_rounded),
                title: Text('Estudiados (${estudiados.length})'),
                children: <Widget>[
                  for (final TemaEstudio t in estudiados) _tema(context, ref, t),
                ],
              ),
            ),
          const SizedBox(height: 16),
          const _TarjetaRecordatorio(),
        ],
      ),
    );
  }

  Widget _encabezado(BuildContext context, PlanEstudio plan, DateTime ahora) {
    final TextTheme texto = Theme.of(context).textTheme;
    final int dias = DateTime(examen.fecha.year, examen.fecha.month, examen.fecha.day)
        .difference(DateTime(ahora.year, ahora.month, ahora.day))
        .inDays;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              examen.unidadAprendizaje,
              style: texto.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              '${DateFormatter.diaCorto(examen.fecha)} · '
              '${DateFormatter.hora(examen.fecha)} h'
              '${dias > 0 ? ' · faltan $dias ${dias == 1 ? 'día' : 'días'}' : ''}',
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: plan.temas.isEmpty ? 0 : plan.estudiados / plan.temas.length,
                minHeight: 10,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              plan.temas.isEmpty
                  ? 'Sin temas todavía'
                  : '${plan.estudiados} de ${plan.temas.length} temas · '
                      '${plan.porcentaje} %',
              style: texto.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aviso(
    BuildContext context,
    IconData icono,
    String mensaje, {
    bool error = false,
  }) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      color: error ? esquema.errorContainer : esquema.secondaryContainer,
      child: ListTile(leading: Icon(icono), title: Text(mensaje)),
    );
  }

  Widget _tema(BuildContext context, WidgetRef ref, TemaEstudio t) {
    final PlanesEstudioNotifier planes = ref.read(planesEstudioProvider.notifier);
    return CheckboxListTile(
      key: ValueKey<String>('tema-${t.id}'),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.only(left: 4),
      value: t.estudiado,
      onChanged: (_) => planes.alternar(examen.id, t.id),
      title: Text(
        t.titulo,
        style: t.estudiado
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : null,
      ),
      secondary: PopupMenuButton<String>(
        tooltip: 'Opciones del tema',
        onSelected: (String accion) => accion == 'editar'
            ? _editarTema(context, ref, t)
            : planes.eliminar(examen.id, t.id),
        itemBuilder: (_) => const <PopupMenuEntry<String>>[
          PopupMenuItem<String>(value: 'editar', child: Text('Editar')),
          PopupMenuItem<String>(value: 'quitar', child: Text('Quitar')),
        ],
      ),
    );
  }

  String _nombreDia(DateTime dia, DateTime ahora) {
    final int diferencia =
        dia.difference(DateTime(ahora.year, ahora.month, ahora.day)).inDays;
    return switch (diferencia) {
      0 => 'Hoy',
      1 => 'Mañana',
      _ => _capitalizar(DateFormatter.diaCorto(dia)),
    };
  }

  static String _capitalizar(String t) =>
      t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';

  Future<void> _capturarTemas(BuildContext context, WidgetRef ref) async {
    final TextEditingController controlador = TextEditingController();
    final String? texto = await showDialog<String>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: const Text('Agregar temas'),
        content: TextField(
          key: const ValueKey<String>('campo-temas'),
          controller: controlador,
          autofocus: true,
          minLines: 5,
          maxLines: 12,
          decoration: const InputDecoration(
            hintText: 'Un tema por renglón.\nPuedes pegarlos de la guía.',
            border: OutlineInputBorder(),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(controlador.text),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    if (texto == null || texto.trim().isEmpty) {
      return;
    }
    await ref
        .read(planesEstudioProvider.notifier)
        .agregarTemas(examen.id, texto.split('\n'));
  }

  Future<void> _editarTema(BuildContext context, WidgetRef ref, TemaEstudio t) async {
    final TextEditingController controlador = TextEditingController(text: t.titulo);
    final String? titulo = await showDialog<String>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: const Text('Editar tema'),
        content: TextField(controller: controlador, autofocus: true),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(controlador.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (titulo != null) {
      await ref.read(planesEstudioProvider.notifier).renombrar(examen.id, t.id, titulo);
    }
  }

  Future<void> _abrirGuia(BuildContext context) async {
    try {
      await LauncherHelper.abrirUrl(examen.guiaUrl);
    } on Failure catch (f) {
      if (context.mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }
}

/// Recordatorio diario: encendido/apagado y hora.
class _TarjetaRecordatorio extends ConsumerWidget {
  const _TarjetaRecordatorio();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ({bool activo, int minutos}) r = ref.watch(recordatorioEstudioProvider);
    final RecordatorioEstudioNotifier notifier =
        ref.read(recordatorioEstudioProvider.notifier);
    final TimeOfDay hora = TimeOfDay(hour: r.minutos ~/ 60, minute: r.minutos % 60);
    return Card(
      child: Column(
        children: <Widget>[
          SwitchListTile(
            secondary: const Icon(Icons.alarm_rounded),
            title: const Text('Recordatorio diario'),
            subtitle: const Text('Te avisa qué temas te tocan cada día'),
            value: r.activo,
            onChanged: (bool v) => notifier.cambiar(activo: v),
          ),
          ListTile(
            enabled: r.activo,
            leading: const Icon(Icons.schedule_rounded),
            title: const Text('Hora'),
            trailing: Text(hora.format(context)),
            onTap: () async {
              final TimeOfDay? nueva =
                  await showTimePicker(context: context, initialTime: hora);
              if (nueva != null) {
                await notifier.cambiar(minutos: nueva.hour * 60 + nueva.minute);
              }
            },
          ),
        ],
      ),
    );
  }
}
