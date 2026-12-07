import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/widgets/admin_ui.dart';
import '../../../core/widgets/campo_fecha.dart';
import '../../../core/widgets/error_view.dart';
import '../domain/entities/aviso.dart';
import 'avisos_provider.dart';

/// Alta o edición de un aviso oficial, con sus fechas clave.
class AvisoFormScreen extends ConsumerStatefulWidget {
  const AvisoFormScreen({super.key, this.aviso});

  /// `null` = aviso nuevo.
  final Aviso? aviso;

  @override
  ConsumerState<AvisoFormScreen> createState() => _AvisoFormScreenState();
}

class _AvisoFormScreenState extends ConsumerState<AvisoFormScreen> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  late final TextEditingController _titulo;
  late final TextEditingController _texto;
  late final TextEditingController _enlace;
  late DateTime _fecha;
  late bool _fijado;
  late List<FechaClave> _fechasClave;
  bool _guardando = false;

  bool get _esNuevo => widget.aviso == null;

  @override
  void initState() {
    super.initState();
    final Aviso? a = widget.aviso;
    _titulo = TextEditingController(text: a?.titulo ?? '');
    _texto = TextEditingController(text: a?.texto ?? '');
    _enlace = TextEditingController(text: a?.enlace ?? '');
    final DateTime hoy = DateTime.now();
    _fecha = a?.fecha ?? DateTime(hoy.year, hoy.month, hoy.day);
    _fijado = a?.fijado ?? false;
    _fechasClave = List<FechaClave>.of(a?.fechasClave ?? const <FechaClave>[]);
  }

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    _enlace.dispose();
    super.dispose();
  }

  Aviso _resultado() => Aviso(
        id: widget.aviso?.id ?? '',
        titulo: _titulo.text.trim(),
        texto: _texto.text.trim(),
        fecha: _fecha,
        enlace: _enlace.text.trim(),
        fijado: _fijado,
        fechasClave: _fechasClave,
      );

  Future<void> _ejecutar(Future<void> Function() accion, String exito) async {
    setState(() => _guardando = true);
    try {
      await accion();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(exito)));
      Navigator.of(context).pop();
    } on Failure catch (falla) {
      if (mounted) {
        mostrarErrorEnSnackbar(context, falla);
      }
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) {
      return;
    }
    final Aviso aviso = _resultado();
    final String? error = validarAviso(aviso);
    if (error != null) {
      mostrarErrorEnSnackbar(context, ValidacionFailure(error));
      return;
    }
    await _ejecutar(
      () => ref.read(avisosAdminProvider.notifier).guardar(aviso),
      _esNuevo ? 'Aviso publicado' : 'Aviso actualizado',
    );
  }

  Future<void> _eliminar() async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: const Text('Borrar aviso'),
        content:
            const Text('Los alumnos dejarán de verlo. No se puede deshacer.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmar == true) {
      await _ejecutar(
        () => ref.read(avisosAdminProvider.notifier).eliminar(widget.aviso!.id),
        'Aviso borrado',
      );
    }
  }

  Future<void> _editarFechaClave([int? indice]) async {
    final FechaClave? resultado = await showDialog<FechaClave>(
      context: context,
      builder: (_) => _DialogoFechaClave(
        inicial: indice == null ? null : _fechasClave[indice],
      ),
    );
    if (resultado == null) {
      return;
    }
    setState(() {
      if (indice == null) {
        _fechasClave.add(resultado);
      } else {
        _fechasClave[indice] = resultado;
      }
      _fechasClave
          .sort((FechaClave a, FechaClave b) => a.fecha.compareTo(b.fecha));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_esNuevo ? 'Nuevo aviso' : 'Editar aviso')),
      body: Form(
        key: _formulario,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: <Widget>[
            SeccionFormulario(
              icono: Icons.article_outlined,
              titulo: 'Contenido',
              children: <Widget>[
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey<String>('campo-titulo'),
                  controller: _titulo,
                  maxLength: maximoTituloAviso,
                  decoration: const InputDecoration(labelText: 'Título'),
                  validator: (String? v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe un título' : null,
                ),
                TextFormField(
                  key: const ValueKey<String>('campo-texto'),
                  controller: _texto,
                  minLines: 3,
                  maxLines: 10,
                  maxLength: maximoTextoAviso,
                  decoration:
                      const InputDecoration(labelText: 'Texto del aviso'),
                ),
                TextFormField(
                  key: const ValueKey<String>('campo-enlace'),
                  controller: _enlace,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Enlace a la publicación original (opcional)',
                    hintText: 'https://www.facebook.com/escomipnmx/…',
                  ),
                  validator: (String? v) {
                    final String t = (v ?? '').trim();
                    return t.isEmpty ||
                            t.startsWith('https://') ||
                            t.startsWith('http://')
                        ? null
                        : 'El enlace debe empezar con https://';
                  },
                ),
              ],
            ),
            SeccionFormulario(
              icono: Icons.schedule_send_outlined,
              titulo: 'Publicación',
              children: <Widget>[
                const SizedBox(height: 12),
                CampoFecha(
                  etiqueta: 'Fecha de publicación',
                  valor: _fecha,
                  onCambio: (DateTime? d) {
                    if (d != null) {
                      setState(() => _fecha = d);
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fijar arriba'),
                  subtitle: const Text('Se muestra antes que los demás avisos'),
                  value: _fijado,
                  onChanged: (bool v) => setState(() => _fijado = v),
                ),
              ],
            ),
            SeccionFormulario(
              icono: Icons.event_available_outlined,
              titulo:
                  'Fechas clave (${_fechasClave.length}/$maximoFechasClave)',
              descripcion: 'Ej.: inicio y fin de inscripción o día de '
                  'aplicación. Sirven para los recordatorios de los alumnos.',
              children: <Widget>[
                for (int i = 0; i < _fechasClave.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_note_outlined),
                    title: Text(_fechasClave[i].titulo),
                    subtitle: Text(
                      '${_fechasClave[i].tipo.etiqueta} · '
                      '${MaterialLocalizations.of(context).formatMediumDate(_fechasClave[i].fecha)}',
                    ),
                    onTap: () => _editarFechaClave(i),
                    trailing: IconButton(
                      tooltip: 'Quitar fecha',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() => _fechasClave.removeAt(i)),
                    ),
                  ),
                const SizedBox(height: 4),
                OutlinedButton.icon(
                  onPressed: _fechasClave.length >= maximoFechasClave
                      ? null
                      : () => _editarFechaClave(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Agregar fecha'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _guardando ? null : _guardar,
              icon: const Icon(Icons.campaign_outlined),
              label: Text(_esNuevo ? 'Publicar aviso' : 'Guardar cambios'),
            ),
            if (!_esNuevo) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _guardando ? null : _eliminar,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Borrar aviso'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DialogoFechaClave extends StatefulWidget {
  const _DialogoFechaClave({this.inicial});

  final FechaClave? inicial;

  @override
  State<_DialogoFechaClave> createState() => _DialogoFechaClaveState();
}

class _DialogoFechaClaveState extends State<_DialogoFechaClave> {
  late TipoFechaClave _tipo;
  late final TextEditingController _descripcion;
  DateTime? _fecha;

  @override
  void initState() {
    super.initState();
    _tipo = widget.inicial?.tipo ?? TipoFechaClave.inscripcion;
    _descripcion =
        TextEditingController(text: widget.inicial?.descripcion ?? '');
    _fecha = widget.inicial?.fecha;
  }

  @override
  void dispose() {
    _descripcion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Fecha clave'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DropdownButtonFormField<TipoFechaClave>(
              initialValue: _tipo,
              decoration: const InputDecoration(labelText: 'Tipo'),
              items: <DropdownMenuItem<TipoFechaClave>>[
                for (final TipoFechaClave t in TipoFechaClave.values)
                  DropdownMenuItem<TipoFechaClave>(
                      value: t, child: Text(t.etiqueta)),
              ],
              onChanged: (TipoFechaClave? t) =>
                  setState(() => _tipo = t ?? TipoFechaClave.otra),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descripcion,
              decoration: const InputDecoration(
                labelText: 'Descripción (opcional)',
                hintText: 'p. ej. Inicio de inscripción',
              ),
            ),
            const SizedBox(height: 8),
            CampoFecha(
              etiqueta: 'Fecha',
              valor: _fecha,
              onCambio: (DateTime? d) => setState(() => _fecha = d),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _fecha == null
              ? null
              : () => Navigator.of(context).pop(FechaClave(
                    tipo: _tipo,
                    fecha: _fecha!,
                    descripcion: _descripcion.text.trim(),
                  )),
          child: const Text('Aceptar'),
        ),
      ],
    );
  }
}
