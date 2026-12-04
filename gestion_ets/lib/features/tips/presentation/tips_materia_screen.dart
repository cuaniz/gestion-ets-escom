import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../domain/tip.dart';
import 'tips_provider.dart';

/// **Tips de una materia (F3.1).** Todos los pueden leer (también los
/// invitados). Con sesión en la nube se puede escribir, marcar como útil y
/// reportar. Los tips son anónimos: solo se muestra "Alumno" y la fecha.
class TipsMateriaScreen extends ConsumerWidget {
  const TipsMateriaScreen({super.key, required this.materia});

  /// Nombre de la materia, como se muestra en el examen.
  final String materia;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Tip>> tips = ref.watch(tipsMateriaProvider(materia));
    final String? uid = ref.watch(tipsRepositoryProvider).uidActual;

    return Scaffold(
      appBar: AppBar(title: Text('Tips · $materia')),
      body: tips.when(
        loading: () => const LoadingView(mensaje: 'Cargando tips…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure
              ? error.message
              : 'No fue posible cargar los tips',
          onReintentar: () => ref.invalidate(tipsMateriaProvider(materia)),
        ),
        data: (List<Tip> lista) => RefreshIndicator(
          onRefresh: () => ref.refresh(tipsMateriaProvider(materia).future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: <Widget>[
              if (uid == null)
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.info_outline_rounded),
                    title: Text('Inicia sesión para participar'),
                    subtitle: Text(
                      'Con tu cuenta puedes escribir tips, marcarlos como '
                      'útiles y reportar los que no sean apropiados.',
                    ),
                  ),
                ),
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Todavía no hay tips de esta materia. '
                    '¿Ya la presentaste? Comparte qué te sirvió.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final Tip t in lista)
                _TarjetaTip(tip: t, uid: uid, materia: materia),
            ],
          ),
        ),
      ),
      floatingActionButton: uid == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'nuevo-tip',
              onPressed: () => _escribirTip(context, ref),
              icon: const Icon(Icons.edit_note_rounded),
              label: const Text('Escribir tip'),
            ),
    );
  }

  Future<void> _escribirTip(BuildContext context, WidgetRef ref) async {
    final bool? publicado = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoNuevoTip(materia: materia),
    );
    if (publicado == true && context.mounted) {
      _aviso(context, 'Tu tip ya está publicado. ¡Gracias!');
    }
  }
}

class _TarjetaTip extends ConsumerWidget {
  const _TarjetaTip({
    required this.tip,
    required this.uid,
    required this.materia,
  });

  final Tip tip;
  final String? uid;
  final String materia;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final bool esMio = tip.esDe(uid);
    final bool votado = tip.votadoPor(uid);
    // Se puede votar con sesión y si no es tuyo.
    final bool puedeVotar = uid != null && !esMio;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tip.texto),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${esMio ? 'Tú' : 'Alumno'} · '
                    '${DateFormatter.fechaCorta(tip.creadoEn)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: esquema.onSurfaceVariant,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: puedeVotar ? () => _alternarUtil(context, ref) : null,
                  icon: Icon(
                    votado ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined,
                  ),
                  label: Text('Útil (${tip.utiles})'),
                ),
                if (uid != null)
                  PopupMenuButton<String>(
                    tooltip: 'Más opciones',
                    onSelected: (String accion) => accion == 'borrar'
                        ? _borrar(context, ref)
                        : _reportar(context, ref),
                    itemBuilder: (_) => <PopupMenuEntry<String>>[
                      if (esMio)
                        const PopupMenuItem<String>(
                          value: 'borrar',
                          child: Text('Borrar mi tip'),
                        )
                      else
                        PopupMenuItem<String>(
                          value: 'reportar',
                          enabled: !tip.reportadoPor(uid),
                          child: Text(tip.reportadoPor(uid)
                              ? 'Ya lo reportaste'
                              : 'Reportar'),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  TipsMateria _notificador(WidgetRef ref) =>
      ref.read(tipsMateriaProvider(materia).notifier);

  Future<void> _alternarUtil(BuildContext context, WidgetRef ref) async {
    try {
      await _notificador(ref).alternarUtil(tip);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }

  Future<void> _reportar(BuildContext context, WidgetRef ref) async {
    final bool? confirmado = await _confirmar(
      context,
      titulo: '¿Reportar este tip?',
      texto: 'Repórtalo si es ofensivo, falso o no tiene que ver con la '
          'materia. Con $umbralReportes reportes se oculta hasta que lo '
          'revise un administrador.',
      accion: 'Reportar',
    );
    if (confirmado != true || !context.mounted) return;
    try {
      await _notificador(ref).reportar(tip);
      if (context.mounted) _aviso(context, 'Gracias, recibimos tu reporte.');
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }

  Future<void> _borrar(BuildContext context, WidgetRef ref) async {
    final bool? confirmado = await _confirmar(
      context,
      titulo: '¿Borrar tu tip?',
      texto: 'Se quitará para todos y no se puede deshacer.',
      accion: 'Borrar',
    );
    if (confirmado != true || !context.mounted) return;
    try {
      await _notificador(ref).eliminar(tip);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }
}

/// Diálogo para escribir un tip nuevo, con contador de caracteres.
class _DialogoNuevoTip extends ConsumerStatefulWidget {
  const _DialogoNuevoTip({required this.materia});

  final String materia;

  @override
  ConsumerState<_DialogoNuevoTip> createState() => _DialogoNuevoTipState();
}

class _DialogoNuevoTipState extends ConsumerState<_DialogoNuevoTip> {
  final TextEditingController _texto = TextEditingController();
  String? _error;
  bool _enviando = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _publicar() async {
    final String? error = validarTextoTip(_texto.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _error = null;
      _enviando = true;
    });
    try {
      await ref
          .read(tipsMateriaProvider(widget.materia).notifier)
          .publicar(_texto.text);
      if (mounted) Navigator.of(context).pop(true);
    } on Failure catch (f) {
      if (mounted) {
        setState(() {
          _error = f.message;
          _enviando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nuevo tip'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Se publica sin tu nombre. Comparte qué te sirvió para '
            'preparar el examen; no pongas datos personales.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _texto,
            autofocus: true,
            minLines: 3,
            maxLines: 8,
            maxLength: largoMaximoTip,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Ej. Practica los ejercicios del final de la guía…',
              border: const OutlineInputBorder(),
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _enviando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _enviando ? null : _publicar,
          child: Text(_enviando ? 'Publicando…' : 'Publicar'),
        ),
      ],
    );
  }
}

Future<bool?> _confirmar(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String accion,
}) =>
    showDialog<bool>(
      context: context,
      builder: (BuildContext contexto) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: Text(accion),
          ),
        ],
      ),
    );

void _aviso(BuildContext context, String mensaje) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(mensaje)));
}
