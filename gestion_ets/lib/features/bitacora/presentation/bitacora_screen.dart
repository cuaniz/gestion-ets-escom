import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/admin_ui.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../domain/registro_bitacora.dart';

/// Últimas ejecuciones del scraper (para el panel de administración).
final AutoDisposeFutureProvider<List<RegistroBitacora>> bitacoraProvider =
    FutureProvider.autoDispose<List<RegistroBitacora>>(
  (Ref ref) => ref.watch(bitacoraRepositoryProvider).recientes(),
);

/// Tarjeta del Panel con la última ejecución del scraper; abre la bitácora.
class TarjetaUltimoScraper extends ConsumerWidget {
  const TarjetaUltimoScraper({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<RegistroBitacora>> bitacora =
        ref.watch(bitacoraProvider);
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final RegistroBitacora? ultimo = bitacora.valueOrNull?.firstOrNull;

    final String subtitulo = bitacora.when(
      loading: () => 'Consultando…',
      error: (Object e, StackTrace _) =>
          e is Failure ? e.message : 'No se pudo leer la bitácora',
      data: (List<RegistroBitacora> l) => ultimo == null
          ? 'Todavía no hay ejecuciones registradas'
          : '${_cuando(ultimo.fecha)} · ${ultimo.resultado.etiqueta}\n${ultimo.resumen}',
    );

    return Card(
      child: ListTile(
        leading: Icon(
          ultimo?.fallo ?? false
              ? Icons.error_outline_rounded
              : Icons.sync_rounded,
          color: ultimo?.fallo ?? false ? esquema.error : esquema.primary,
        ),
        title: const Text('Última revisión de la página oficial'),
        subtitle: Text(subtitulo, maxLines: 3, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const BitacoraScreen()),
        ),
      ),
    );
  }
}

String _cuando(DateTime fecha) {
  final DateTime local = fecha.toLocal();
  return '${DateFormatter.fechaCorta(local)} ${DateFormatter.hora(local)}';
}

/// Bitácora de ejecuciones del scraper: fecha, materias leídas y errores.
class BitacoraScreen extends ConsumerWidget {
  const BitacoraScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<RegistroBitacora>> bitacora =
        ref.watch(bitacoraProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Bitácora del scraper')),
      body: bitacora.when(
        loading: () => const LoadingView(mensaje: 'Cargando bitácora…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje:
              error is Failure ? error.message : 'No se pudo leer la bitácora',
          onReintentar: () => ref.invalidate(bitacoraProvider),
        ),
        data: (List<RegistroBitacora> registros) => RefreshIndicator(
          onRefresh: () => ref.refresh(bitacoraProvider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: SeccionFormulario(
                  icono: Icons.info_outline_rounded,
                  titulo: '¿Cada cuánto revisa?',
                  descripcion: 'El scraper revisa la página cada 2 horas en '
                      'temporada de ETS y una vez al día fuera de ella. Si '
                      'falla, los datos guardados no se tocan.',
                  children: <Widget>[],
                ),
              ),
              if (registros.isEmpty)
                const VistaVacia(
                  icono: Icons.history_rounded,
                  mensaje: 'Sin ejecuciones registradas.',
                ),
              for (final MapEntry<DateTime, List<RegistroBitacora>> dia
                  in _porDia(registros)) ...<Widget>[
                EncabezadoGrupo(
                  icono: Icons.event_rounded,
                  titulo: _tituloDia(dia.key),
                  detalle: dia.value.length == 1
                      ? '1 revisión'
                      : '${dia.value.length} revisiones',
                ),
                for (final RegistroBitacora r in dia.value)
                  _FilaRegistro(registro: r),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Agrupa los registros por día (hora local), en el orden en que llegan.
List<MapEntry<DateTime, List<RegistroBitacora>>> _porDia(
  List<RegistroBitacora> registros,
) {
  final Map<DateTime, List<RegistroBitacora>> dias =
      <DateTime, List<RegistroBitacora>>{};
  for (final RegistroBitacora r in registros) {
    final DateTime local = r.fecha.toLocal();
    dias
        .putIfAbsent(
          DateTime(local.year, local.month, local.day),
          () => <RegistroBitacora>[],
        )
        .add(r);
  }
  return dias.entries.toList();
}

String _tituloDia(DateTime dia) {
  final String larga = DateFormatter.fechaLarga(dia);
  return larga.isEmpty ? larga : larga[0].toUpperCase() + larga.substring(1);
}

class _FilaRegistro extends StatelessWidget {
  const _FilaRegistro({required this.registro});

  final RegistroBitacora registro;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final List<String> detalle = <String>[
      ...registro.detalleModificadas.map((String m) => 'Cambió $m'),
      ...registro.advertencias.map((String a) => 'Advertencia: $a'),
    ];
    final Color colorEstado = registro.fallo ? esquema.error : esquema.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: esquema.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: registro.fallo ? esquema.error : esquema.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Icon(
            registro.fallo
                ? Icons.error_outline_rounded
                : (registro.resultado == ResultadoScraper.conCambios
                    ? Icons.change_circle_outlined
                    : Icons.check_circle_outline_rounded),
            color: colorEstado,
          ),
          title: Text(
            '${DateFormatter.hora(registro.fecha.toLocal())} · '
            '${registro.resultado.etiqueta}',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          subtitle: Text(registro.resumen,
              maxLines: 2, overflow: TextOverflow.ellipsis),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
                'Periodo: ${registro.periodoId.isEmpty ? '—' : registro.periodoId}'),
            Text(
                'Origen: ${registro.origen == 'manual' ? 'manual' : 'programada'}'
                ' · ${(registro.duracion.inMilliseconds / 1000).toStringAsFixed(1)} s'),
            if (registro.fallo && registro.error.isNotEmpty)
              SelectableText(registro.error),
            for (final String d in detalle) Text('• $d'),
          ],
        ),
      ),
    );
  }
}
