import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../domain/grupo_estudio.dart';
import 'grupos_provider.dart';

/// Pestaña **Grupos** de Panel → Reportes: el administrador revisa los
/// grupos reportados, puede ver su enlace y decide si se muestran, se ocultan
/// o se borran.
class GruposReportadosLista extends ConsumerWidget {
  const GruposReportadosLista({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<GrupoEstudio>> grupos =
        ref.watch(gruposReportadosProvider);
    return grupos.when(
      loading: () => const LoadingView(mensaje: 'Cargando grupos…'),
      error: (Object error, StackTrace _) => ErrorView(
        mensaje: error is Failure
            ? error.message
            : 'No fue posible cargar los grupos',
        onReintentar: () => ref.invalidate(gruposReportadosProvider),
      ),
      data: (List<GrupoEstudio> lista) => RefreshIndicator(
        onRefresh: () => ref.refresh(gruposReportadosProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: <Widget>[
            if (lista.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No hay grupos reportados.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final GrupoEstudio g in lista) _TarjetaModeracion(grupo: g),
          ],
        ),
      ),
    );
  }
}

class _TarjetaModeracion extends ConsumerWidget {
  const _TarjetaModeracion({required this.grupo});

  final GrupoEstudio grupo;

  String get _estado {
    if (grupo.oculto) {
      return grupo.revisado
          ? 'Oculto por ti'
          : 'Oculto por reportes · sin revisar';
    }
    return grupo.revisado ? 'Visible · revisado' : 'Visible';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextStyle? pequeno = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: esquema.onSurfaceVariant,
        );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(grupo.nombre,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${grupo.materia} · ${grupo.periodo}', style: pequeno),
            if (grupo.descripcion.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(grupo.descripcion),
            ],
            const SizedBox(height: 6),
            Text(
              '${grupo.plataforma.etiqueta} · ${grupo.reportes} '
              '${grupo.reportes == 1 ? 'reporte' : 'reportes'} · '
              '${grupo.integrantes} integrantes · '
              '${DateFormatter.fechaCorta(grupo.creadoEn)}',
              style: pequeno,
            ),
            Text(
              _estado,
              style: pequeno?.copyWith(
                color: grupo.oculto ? esquema.error : null,
                fontWeight: FontWeight.w600,
              ),
            ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: <Widget>[
                TextButton.icon(
                  onPressed: () => _verEnlace(context, ref),
                  icon: const Icon(Icons.link_rounded),
                  label: const Text('Ver enlace'),
                ),
                if (grupo.oculto)
                  TextButton.icon(
                    onPressed: () => _moderar(context, ref, oculto: false),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Mostrar'),
                  )
                else
                  TextButton.icon(
                    onPressed: () => _moderar(context, ref, oculto: true),
                    icon: const Icon(Icons.visibility_off_outlined),
                    label: const Text('Ocultar'),
                  ),
                TextButton.icon(
                  onPressed: () => _borrar(context, ref),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Borrar'),
                  style: TextButton.styleFrom(foregroundColor: esquema.error),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Muestra el enlace para revisarlo sin abrirlo.
  Future<void> _verEnlace(BuildContext context, WidgetRef ref) async {
    try {
      final String enlace =
          await ref.read(gruposRepositoryProvider).enlace(grupo.id);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (BuildContext contexto) => AlertDialog(
          title: const Text('Enlace del grupo'),
          content: SelectableText(enlace),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(contexto).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }

  Future<void> _moderar(
    BuildContext context,
    WidgetRef ref, {
    required bool oculto,
  }) async {
    try {
      await ref
          .read(gruposReportadosProvider.notifier)
          .moderar(grupo, oculto: oculto);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }

  Future<void> _borrar(BuildContext context, WidgetRef ref) async {
    final bool? confirmado = await showDialog<bool>(
      context: context,
      builder: (BuildContext contexto) => AlertDialog(
        title: const Text('¿Borrar este grupo?'),
        content: const Text('Se quitará de la app y no se puede deshacer.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !context.mounted) return;
    try {
      await ref.read(gruposReportadosProvider.notifier).eliminar(grupo);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }
}
