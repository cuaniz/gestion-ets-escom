import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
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
    final AsyncValue<List<RegistroBitacora>> bitacora = ref.watch(bitacoraProvider);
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
          ultimo?.fallo ?? false ? Icons.error_outline_rounded : Icons.sync_rounded,
          color: ultimo?.fallo ?? false ? esquema.error : esquema.primary,
        ),
        title: const Text('Scraper de la página oficial'),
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
    final AsyncValue<List<RegistroBitacora>> bitacora = ref.watch(bitacoraProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Bitácora del scraper')),
      body: bitacora.when(
        loading: () => const LoadingView(mensaje: 'Cargando bitácora…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure ? error.message : 'No se pudo leer la bitácora',
          onReintentar: () => ref.invalidate(bitacoraProvider),
        ),
        data: (List<RegistroBitacora> registros) => RefreshIndicator(
          onRefresh: () => ref.refresh(bitacoraProvider.future),
          child: ListView(
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  'El scraper revisa la página cada 2 horas en temporada de '
                  'ETS y una vez al día fuera de ella. Si falla, los datos '
                  'guardados no se tocan.',
                ),
              ),
              if (registros.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Sin ejecuciones registradas.', textAlign: TextAlign.center),
                ),
              for (final RegistroBitacora r in registros) _FilaRegistro(registro: r),
            ],
          ),
        ),
      ),
    );
  }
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
    return ExpansionTile(
      leading: Icon(
        registro.fallo
            ? Icons.error_outline_rounded
            : (registro.resultado == ResultadoScraper.conCambios
                ? Icons.change_circle_outlined
                : Icons.check_circle_outline_rounded),
        color: registro.fallo ? esquema.error : esquema.primary,
      ),
      title: Text('${_cuando(registro.fecha)} · ${registro.resultado.etiqueta}'),
      subtitle: Text(registro.resumen, maxLines: 2, overflow: TextOverflow.ellipsis),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Periodo: ${registro.periodoId.isEmpty ? '—' : registro.periodoId}'),
        Text('Origen: ${registro.origen == 'manual' ? 'manual' : 'programada'}'
            ' · ${(registro.duracion.inMilliseconds / 1000).toStringAsFixed(1)} s'),
        if (registro.fallo && registro.error.isNotEmpty) SelectableText(registro.error),
        for (final String d in detalle) Text('• $d'),
      ],
    );
  }
}
