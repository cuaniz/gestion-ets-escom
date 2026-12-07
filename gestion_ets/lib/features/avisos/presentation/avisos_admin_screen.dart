import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/admin_ui.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../domain/entities/aviso.dart';
import 'aviso_form_screen.dart';
import 'avisos_provider.dart';

/// Pestaña **Avisos** del panel: publicar, editar y borrar avisos oficiales.
class AvisosAdminScreen extends ConsumerWidget {
  const AvisosAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Aviso>> avisos = ref.watch(avisosAdminProvider);
    return Scaffold(
      body: avisos.when(
        loading: () => const LoadingView(mensaje: 'Cargando avisos…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure
              ? error.message
              : 'No fue posible cargar los avisos',
          onReintentar: () => ref.invalidate(avisosAdminProvider),
        ),
        data: (List<Aviso> lista) => RefreshIndicator(
          onRefresh: () => ref.refresh(avisosAdminProvider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: <Widget>[
              if (lista.isEmpty)
                const VistaVacia(
                  icono: Icons.campaign_outlined,
                  mensaje: 'Aún no hay avisos. Publica el primero con el '
                      'botón "Nuevo aviso".',
                ),
              ..._grupo(
                lista.where((Aviso a) => a.fijado).toList(),
                icono: Icons.push_pin_outlined,
                titulo: 'Fijados arriba',
              ),
              ..._grupo(
                lista.where((Aviso a) => !a.fijado).toList(),
                icono: Icons.campaign_outlined,
                titulo: 'Publicados',
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'nuevo-aviso',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AvisoFormScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo aviso'),
      ),
    );
  }

  /// Encabezado y tarjetas de un grupo de avisos (nada si está vacío).
  List<Widget> _grupo(
    List<Aviso> avisos, {
    required IconData icono,
    required String titulo,
  }) {
    if (avisos.isEmpty) {
      return const <Widget>[];
    }
    return <Widget>[
      EncabezadoGrupo(
        icono: icono,
        titulo: titulo,
        detalle: avisos.length == 1 ? '1 aviso' : '${avisos.length} avisos',
      ),
      for (final Aviso a in avisos) _TarjetaAviso(aviso: a),
    ];
  }
}

class _TarjetaAviso extends StatelessWidget {
  const _TarjetaAviso({required this.aviso});

  final Aviso aviso;

  @override
  Widget build(BuildContext context) {
    final int fechas = aviso.fechasClave.length;
    return TarjetaAdmin(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => AvisoFormScreen(aviso: aviso)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TituloTarjeta(aviso.titulo),
          if (aviso.texto.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                aviso.texto,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          EtiquetasTarjeta(
            etiquetas: <Widget>[
              if (aviso.fijado)
                const EtiquetaEstado(
                  texto: 'Fijado',
                  icono: Icons.push_pin_rounded,
                ),
              EtiquetaDato(
                icono: Icons.calendar_today_outlined,
                texto: DateFormatter.fechaCorta(aviso.fecha),
              ),
              if (fechas > 0)
                EtiquetaDato(
                  icono: Icons.event_available_outlined,
                  texto: fechas == 1 ? '1 fecha clave' : '$fechas fechas clave',
                ),
              if (aviso.enlace.trim().isNotEmpty)
                const EtiquetaDato(
                    icono: Icons.link_rounded, texto: 'Con enlace'),
            ],
          ),
        ],
      ),
    );
  }
}
