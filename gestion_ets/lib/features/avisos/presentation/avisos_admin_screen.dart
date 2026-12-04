import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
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
          mensaje: error is Failure ? error.message : 'No fue posible cargar los avisos',
          onReintentar: () => ref.invalidate(avisosAdminProvider),
        ),
        data: (List<Aviso> lista) => RefreshIndicator(
          onRefresh: () => ref.refresh(avisosAdminProvider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: <Widget>[
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Aún no hay avisos. Publica el primero con el botón '
                    '"Nuevo aviso".',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final Aviso a in lista)
                Card(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: ListTile(
                    leading: Icon(
                      a.fijado ? Icons.push_pin_rounded : Icons.campaign_outlined,
                      color: a.fijado ? Theme.of(context).colorScheme.primary : null,
                    ),
                    title: Text(a.titulo),
                    subtitle: Text(
                      '${DateFormatter.fechaCorta(a.fecha)}'
                      '${a.fechasClave.isEmpty ? '' : ' · ${a.fechasClave.length} fechas clave'}'
                      '${a.texto.isEmpty ? '' : '\n${a.texto}'}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => AvisoFormScreen(aviso: a)),
                    ),
                  ),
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
}
