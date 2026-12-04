import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../domain/tip.dart';
import 'tips_provider.dart';

/// Panel → **Tips reportados**: el administrador revisa los tips que los
/// alumnos reportaron y decide si se muestran, se ocultan o se borran.
class TipsModeracionScreen extends ConsumerWidget {
  const TipsModeracionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Tip>> tips = ref.watch(tipsReportadosProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tips reportados')),
      body: tips.when(
        loading: () => const LoadingView(mensaje: 'Cargando tips…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure
              ? error.message
              : 'No fue posible cargar los tips',
          onReintentar: () => ref.invalidate(tipsReportadosProvider),
        ),
        data: (List<Tip> lista) => RefreshIndicator(
          onRefresh: () => ref.refresh(tipsReportadosProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: <Widget>[
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No hay tips reportados.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final Tip t in lista) _TarjetaModeracion(tip: t),
            ],
          ),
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
      return tip.revisado ? 'Oculto por ti' : 'Oculto por reportes · sin revisar';
    }
    return tip.revisado ? 'Visible · revisado' : 'Visible';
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
            Text(tip.materia, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(tip.texto),
            const SizedBox(height: 6),
            Text(
              '${tip.reportes} ${tip.reportes == 1 ? 'reporte' : 'reportes'} · '
              '${tip.utiles} útil · ${DateFormatter.fechaCorta(tip.creadoEn)}',
              style: pequeno,
            ),
            Text(
              _estado,
              style: pequeno?.copyWith(
                color: tip.oculto ? esquema.error : null,
                fontWeight: FontWeight.w600,
              ),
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
      await ref.read(tipsReportadosProvider.notifier).moderar(tip, oculto: oculto);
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
