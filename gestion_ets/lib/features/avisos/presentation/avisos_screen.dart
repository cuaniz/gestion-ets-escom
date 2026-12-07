import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../exams/presentation/widgets/material_profesor.dart'
    show abrirMaterialProfesor;
import '../domain/entities/aviso.dart';
import '../domain/usecases/obtener_avisos_usecase.dart';

/// Tablón de avisos de los alumnos (con copia guardada para usarlo sin
/// internet).
final FutureProvider<TablonAvisos> tablonAvisosProvider =
    FutureProvider<TablonAvisos>(
  (Ref ref) => ref.watch(obtenerAvisosUseCaseProvider).ejecutar(),
);

/// Pestaña **Avisos**: avisos oficiales de ESCOM (fijados arriba), con su
/// fecha, enlace a la publicación original y fechas clave.
///
/// El tablón se guarda mientras la app está abierta; [alMostrarse] avisa
/// cada vez que el alumno entra a la pestaña para volver a descargarlo
/// (si no, un aviso publicado después no aparecía).
class AvisosScreen extends ConsumerStatefulWidget {
  const AvisosScreen({super.key, this.alMostrarse});

  final Listenable? alMostrarse;

  @override
  ConsumerState<AvisosScreen> createState() => _AvisosScreenState();
}

class _AvisosScreenState extends ConsumerState<AvisosScreen> {
  @override
  void initState() {
    super.initState();
    widget.alMostrarse?.addListener(_actualizar);
  }

  @override
  void didUpdateWidget(AvisosScreen anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.alMostrarse != widget.alMostrarse) {
      anterior.alMostrarse?.removeListener(_actualizar);
      widget.alMostrarse?.addListener(_actualizar);
    }
  }

  @override
  void dispose() {
    widget.alMostrarse?.removeListener(_actualizar);
    super.dispose();
  }

  void _actualizar() => ref.invalidate(tablonAvisosProvider);

  @override
  Widget build(BuildContext context) {
    final AsyncValue<TablonAvisos> tablon = ref.watch(tablonAvisosProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Avisos')),
      body: tablon.when(
        loading: () => const LoadingView(mensaje: 'Cargando avisos…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure
              ? '${error.message}. Los avisos se verán aquí cuando tengas internet.'
              : 'No fue posible cargar los avisos',
          onReintentar: () => ref.invalidate(tablonAvisosProvider),
        ),
        data: (TablonAvisos t) => RefreshIndicator(
          onRefresh: () => ref.refresh(tablonAvisosProvider.future),
          child: _Contenido(tablon: t),
        ),
      ),
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({required this.tablon});

  final TablonAvisos tablon;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final List<({FechaClave fecha, Aviso aviso})> proximas =
        proximasFechasClave(tablon.avisos, DateTime.now());

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        if (tablon.sinConexion)
          Card(
            color: esquema.surfaceContainerHighest,
            child: ListTile(
              leading: const Icon(Icons.cloud_off_rounded),
              title: const Text('Sin conexión'),
              subtitle: Text(
                'Mostrando los avisos guardados'
                '${tablon.guardadoEn == null ? '' : ' el ${DateFormatter.fechaCorta(tablon.guardadoEn!)}'}.',
              ),
            ),
          ),
        if (proximas.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Text(
              'Próximas fechas',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Card(
            child: Column(
              children: <Widget>[
                for (final ({FechaClave fecha, Aviso aviso}) p in proximas.take(5))
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.event_rounded),
                    title: Text(p.fecha.titulo),
                    subtitle: Text('${DateFormatter.fechaLarga(p.fecha.fecha)} · ${p.aviso.titulo}'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (tablon.avisos.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'Todavía no hay avisos publicados.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final Aviso a in tablon.avisos) TarjetaAviso(aviso: a),
      ],
    );
  }
}

/// Un aviso del tablón.
class TarjetaAviso extends StatelessWidget {
  const TarjetaAviso({super.key, required this.aviso});

  final Aviso aviso;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (aviso.fijado) ...<Widget>[
                  Icon(Icons.push_pin_rounded, size: 18, color: esquema.primary),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    aviso.titulo,
                    style: texto.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${aviso.fijado ? 'Fijado · ' : ''}${DateFormatter.fechaLarga(aviso.fecha)}',
              style: texto.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
            ),
            if (aviso.texto.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              SelectableText(aviso.texto),
            ],
            if (aviso.fechasClave.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final FechaClave f in aviso.fechasClave)
                    Chip(
                      avatar: const Icon(Icons.event_outlined, size: 16),
                      label: Text('${f.titulo}: ${DateFormatter.diaCorto(f.fecha)}'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            if (aviso.enlace.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      abrirMaterialProfesor(context, aviso.enlace, 'enlace del aviso'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Ver publicación original'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
