import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/dependencias_providers.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/launcher_helper.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../domain/grupo_estudio.dart';
import 'grupos_provider.dart';

/// Abre un enlace externo. Se puede cambiar en las pruebas.
typedef AbridorEnlace = Future<void> Function(String enlace);

Future<void> _abrirConLauncher(String enlace) => LauncherHelper.abrirUrl(
      enlace,
      mensajeError: 'No fue posible abrir el grupo',
    );

/// **Grupos de estudio de una materia en un periodo (F3.2).** Los invitados
/// ven qué grupos hay; con sesión se puede crear uno, unirse (abre el
/// enlace de WhatsApp, Telegram o Discord) y reportar.
class GruposEstudioScreen extends ConsumerWidget {
  const GruposEstudioScreen({
    super.key,
    required this.materia,
    required this.periodo,
    this.abrirEnlace = _abrirConLauncher,
  });

  final String materia;
  final String periodo;
  final AbridorEnlace abrirEnlace;

  MateriaPeriodo get _llave => (materia: materia, periodo: periodo);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<GrupoEstudio>> grupos =
        ref.watch(gruposMateriaProvider(_llave));
    final String? uid = ref.watch(gruposRepositoryProvider).uidActual;

    return Scaffold(
      appBar: AppBar(title: Text('Grupos · $materia')),
      body: grupos.when(
        loading: () => const LoadingView(mensaje: 'Cargando grupos…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure
              ? error.message
              : 'No fue posible cargar los grupos',
          onReintentar: () => ref.invalidate(gruposMateriaProvider(_llave)),
        ),
        data: (List<GrupoEstudio> lista) => RefreshIndicator(
          onRefresh: () => ref.refresh(gruposMateriaProvider(_llave).future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: <Widget>[
              Text(
                'Periodo $periodo · Los grupos son de los propios alumnos; '
                'la app solo ayuda a encontrarlos.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              if (uid == null)
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.lock_outline_rounded),
                    title: Text('Inicia sesión para unirte'),
                    subtitle: Text(
                      'Los enlaces de los grupos solo los ven las cuentas '
                      'con sesión. También puedes crear el tuyo.',
                    ),
                  ),
                ),
              if (lista.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Todavía no hay grupos de esta materia en este periodo. '
                    'Crea uno y comparte el enlace de tu grupo.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final GrupoEstudio g in lista)
                _TarjetaGrupo(
                  grupo: g,
                  uid: uid,
                  llave: _llave,
                  abrirEnlace: abrirEnlace,
                ),
            ],
          ),
        ),
      ),
      floatingActionButton: uid == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'nuevo-grupo',
              onPressed: () async {
                final bool? creado = await showDialog<bool>(
                  context: context,
                  builder: (_) => _DialogoNuevoGrupo(llave: _llave),
                );
                if (creado == true && context.mounted) {
                  _aviso(context, 'Tu grupo ya aparece en la lista.');
                }
              },
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Crear grupo'),
            ),
    );
  }
}

class _TarjetaGrupo extends ConsumerWidget {
  const _TarjetaGrupo({
    required this.grupo,
    required this.uid,
    required this.llave,
    required this.abrirEnlace,
  });

  final GrupoEstudio grupo;
  final String? uid;
  final MateriaPeriodo llave;
  final AbridorEnlace abrirEnlace;

  GruposMateria _notificador(WidgetRef ref) =>
      ref.read(gruposMateriaProvider(llave).notifier);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool esMio = grupo.esDe(uid);
    final bool soyMiembro = grupo.tieneMiembro(uid);
    final ColorScheme esquema = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    grupo.nombre,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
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
                          child: Text('Borrar mi grupo'),
                        )
                      else
                        PopupMenuItem<String>(
                          value: 'reportar',
                          enabled: !grupo.reportadoPor(uid),
                          child: Text(grupo.reportadoPor(uid)
                              ? 'Ya lo reportaste'
                              : 'Reportar'),
                        ),
                    ],
                  ),
              ],
            ),
            if (grupo.descripcion.isNotEmpty) ...<Widget>[
              Text(grupo.descripcion),
              const SizedBox(height: 4),
            ],
            Text(
              '${grupo.plataforma.etiqueta} · ${grupo.integrantes} '
              '${grupo.integrantes == 1 ? 'integrante' : 'integrantes'}'
              '${esMio ? ' · Lo creaste tú' : ''}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: esquema.onSurfaceVariant,
                  ),
            ),
            if (uid != null) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  FilledButton.tonalIcon(
                    onPressed: () => _entrar(context, ref, soyMiembro),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: Text(soyMiembro
                        ? 'Abrir en ${grupo.plataforma.etiqueta}'
                        : 'Unirme'),
                  ),
                  if (soyMiembro && !esMio)
                    TextButton(
                      onPressed: () => _salir(context, ref),
                      child: const Text('Ya no estoy'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Se marca como integrante (si no lo era) y abre el enlace.
  Future<void> _entrar(
      BuildContext context, WidgetRef ref, bool soyMiembro) async {
    try {
      final String enlace =
          await ref.read(gruposRepositoryProvider).enlace(grupo.id);
      if (!soyMiembro) {
        await _notificador(ref).alternarMiembro(grupo);
      }
      await abrirEnlace(enlace);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }

  Future<void> _salir(BuildContext context, WidgetRef ref) async {
    try {
      await _notificador(ref).alternarMiembro(grupo);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }

  Future<void> _reportar(BuildContext context, WidgetRef ref) async {
    final bool? confirmado = await _confirmar(
      context,
      titulo: '¿Reportar este grupo?',
      texto: 'Repórtalo si el enlace no funciona, no es de la materia o es '
          'ofensivo. Con $umbralReportes reportes se oculta hasta que lo '
          'revise un administrador.',
      accion: 'Reportar',
    );
    if (confirmado != true || !context.mounted) return;
    try {
      await _notificador(ref).reportar(grupo);
      if (context.mounted) _aviso(context, 'Gracias, recibimos tu reporte.');
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }

  Future<void> _borrar(BuildContext context, WidgetRef ref) async {
    final bool? confirmado = await _confirmar(
      context,
      titulo: '¿Borrar tu grupo?',
      texto: 'Dejará de aparecer en la app (tu grupo de WhatsApp, Telegram '
          'o Discord no se borra). No se puede deshacer.',
      accion: 'Borrar',
    );
    if (confirmado != true || !context.mounted) return;
    try {
      await _notificador(ref).eliminar(grupo);
    } on Failure catch (f) {
      if (context.mounted) mostrarErrorEnSnackbar(context, f);
    }
  }
}

/// Formulario para crear un grupo: nombre, descripción y enlace.
class _DialogoNuevoGrupo extends ConsumerStatefulWidget {
  const _DialogoNuevoGrupo({required this.llave});

  final MateriaPeriodo llave;

  @override
  ConsumerState<_DialogoNuevoGrupo> createState() => _DialogoNuevoGrupoState();
}

class _DialogoNuevoGrupoState extends ConsumerState<_DialogoNuevoGrupo> {
  final TextEditingController _nombre = TextEditingController();
  final TextEditingController _descripcion = TextEditingController();
  final TextEditingController _enlace = TextEditingController();
  String? _error;
  bool _enviando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _descripcion.dispose();
    _enlace.dispose();
    super.dispose();
  }

  Future<void> _crear() async {
    final String? error = validarGrupo(
      nombre: _nombre.text,
      descripcion: _descripcion.text,
      enlace: _enlace.text,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _error = null;
      _enviando = true;
    });
    try {
      await ref.read(gruposMateriaProvider(widget.llave).notifier).crear(
            nombre: _nombre.text,
            descripcion: _descripcion.text,
            enlace: _enlace.text,
          );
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
      title: const Text('Nuevo grupo'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '${widget.llave.materia} · ${widget.llave.periodo}. Pega la '
              'invitación de tu grupo de WhatsApp, Telegram o Discord.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('grupo-nombre'),
              controller: _nombre,
              maxLength: largoMaximoNombreGrupo,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nombre del grupo',
                hintText: 'Ej. Repaso en las tardes',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('grupo-descripcion'),
              controller: _descripcion,
              maxLength: largoMaximoDescripcionGrupo,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Descripción (opcional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('grupo-enlace'),
              controller: _enlace,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'Enlace de invitación',
                hintText: 'https://chat.whatsapp.com/…',
                border: const OutlineInputBorder(),
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _enviando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _enviando ? null : _crear,
          child: Text(_enviando ? 'Creando…' : 'Crear'),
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
