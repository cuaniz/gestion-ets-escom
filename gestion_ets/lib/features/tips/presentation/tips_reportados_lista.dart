import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/admin_ui.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../domain/tip.dart';
import 'tips_provider.dart';

/// Pestaña **Tips** de Panel → Reportes: el administrador revisa los tips
/// que los alumnos reportaron y decide si se muestran, se ocultan o se
/// borran.
class TipsReportadosLista extends ConsumerWidget {
  const TipsReportadosLista({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Tip>> tips = ref.watch(tipsReportadosProvider);
    return tips.when(
      loading: () => const LoadingView(mensaje: 'Cargando tips…'),
      error: (Object error, StackTrace _) => ErrorView(
        mensaje:
            error is Failure ? error.message : 'No fue posible cargar los tips',
        onReintentar: () => ref.invalidate(tipsReportadosProvider),
      ),
      data: (List<Tip> lista) => RefreshIndicator(
        onRefresh: () => ref.refresh(tipsReportadosProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: <Widget>[
            if (lista.isEmpty)
              const VistaVacia(
                icono: Icons.verified_user_outlined,
                mensaje: 'No hay tips reportados.',
              ),
            for (final Tip t in lista) _TarjetaModeracion(tip: t),
          ],
        ),
      ),
    );
  }
}

class _TarjetaModeracion extends ConsumerWidget {
  const _TarjetaModeracion({required this.tip});

  final Tip tip;

  String get _estado {
    if (tip.oculto) {
      return tip.revisado
          ? 'Oculto por ti'
          : 'Oculto por reportes · sin revisar';
    }
    return tip.revisado ? 'Visible · revisado' : 'Visible';
  }

  /// Oculto por los reportes y todavía sin revisar: pide atención.
  bool get _pendiente => tip.oculto && !tip.revisado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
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
            TituloTarjeta(tip.materia),
            const SizedBox(height: 4),
            Text(tip.texto),
            EtiquetasTarjeta(
              etiquetas: <Widget>[
                EtiquetaEstado(
                  texto: _estado,
                  icono: tip.oculto
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  tono: tip.oculto ? TonoEstado.alerta : TonoEstado.neutro,
                ),
                EtiquetaDato(
                  icono: Icons.flag_outlined,
                  texto: '${tip.reportes} '
                      '${tip.reportes == 1 ? 'reporte' : 'reportes'}',
                ),
                EtiquetaDato(
                  icono: Icons.thumb_up_outlined,
                  texto: '${tip.utiles} útil',
                ),
                EtiquetaDato(
                  icono: Icons.calendar_today_outlined,
                  texto: DateFormatter.fechaCorta(tip.creadoEn),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: <Widget>[
                if (tip.oculto)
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

  Future<void> _moderar(
    BuildContext context,
    WidgetRef ref, {
    required bool oculto,
  }) async {
    try {
      await ref
          .read(tipsReportadosProvider.notifier)
          .moderar(tip, oculto: oculto);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }

  Future<void> _borrar(BuildContext context, WidgetRef ref) async {
    final bool? confirmado = await showDialog<bool>(
      context: context,
      builder: (BuildContext contexto) => AlertDialog(
        title: const Text('¿Borrar este tip?'),
        content: const Text('Se quitará para todos y no se puede deshacer.'),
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
      await ref.read(tipsReportadosProvider.notifier).eliminar(tip);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }
}
