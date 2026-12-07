import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/admin_ui.dart';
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
              const VistaVacia(
                icono: Icons.verified_user_outlined,
                mensaje: 'No hay grupos reportados.',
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

  /// Oculto por los reportes y todavía sin revisar: pide atención.
  bool get _pendiente => grupo.oculto && !grupo.revisado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextStyle? pequeno = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: esquema.onSurfaceVariant,
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: esquema.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _pendiente ? esquema.error : esquema.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TituloTarjeta(grupo.nombre),
            Text('${grupo.materia} · ${grupo.periodo}', style: pequeno),
            if (grupo.descripcion.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(grupo.descripcion),
            ],
            EtiquetasTarjeta(
              etiquetas: <Widget>[
                EtiquetaEstado(
                  texto: _estado,
                  icono: grupo.oculto
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  tono: grupo.oculto ? TonoEstado.alerta : TonoEstado.neutro,
                ),
                EtiquetaDato(
                  icono: Icons.forum_outlined,
                  texto: grupo.plataforma.etiqueta,
                ),
                EtiquetaDato(
                  icono: Icons.flag_outlined,
                  texto: '${grupo.reportes} '
                      '${grupo.reportes == 1 ? 'reporte' : 'reportes'}',
                ),
                EtiquetaDato(
                  icono: Icons.people_outline_rounded,
                  texto: '${grupo.integrantes} integrantes',
                ),
                EtiquetaDato(
                  icono: Icons.calendar_today_outlined,
                  texto: DateFormatter.fechaCorta(grupo.creadoEn),
                ),
              ],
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
