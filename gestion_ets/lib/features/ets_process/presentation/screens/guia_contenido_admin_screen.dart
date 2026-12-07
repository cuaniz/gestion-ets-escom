import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/admin_ui.dart';
import '../../../../core/widgets/error_view.dart';
import '../../domain/entities/ets_proceso_models.dart';
import '../providers/ets_proceso_provider.dart';

/// Id para un elemento nuevo a partir de su título (sin acentos ni
/// espacios), sin repetir los existentes.
String idNuevo(String titulo, Iterable<String> existentes) {
  const String con = 'áéíóúüñ';
  const String sin = 'aeiouun';
  final StringBuffer b = StringBuffer();
  for (final String c in titulo.toLowerCase().split('')) {
    final int i = con.indexOf(c);
    b.write(i >= 0 ? sin[i] : c);
  }
  final String base = b
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final String raiz = base.isEmpty ? 'elemento' : base;
  final Set<String> usados = existentes.toSet();
  String id = raiz;
  for (int n = 2; usados.contains(id); n++) {
    id = '${raiz}_$n';
  }
  return id;
}

/// Editor de los **pasos del trámite** y los **documentos** de la guía. Los
/// cambios se ven aquí y se publican para todos con "Publicar".
class GuiaContenidoAdminScreen extends ConsumerStatefulWidget {
  const GuiaContenidoAdminScreen({super.key});

  @override
  ConsumerState<GuiaContenidoAdminScreen> createState() =>
      _GuiaContenidoAdminScreenState();
}

class _GuiaContenidoAdminScreenState
    extends ConsumerState<GuiaContenidoAdminScreen> {
  late List<PasoChecklistInfo> _pasos;
  late List<DocumentoRequisito> _documentos;
  bool _cambios = false;
  bool _publicando = false;

  @override
  void initState() {
    super.initState();
    final GuiaTramite guia = ref.read(guiaTramiteProvider);
    _pasos = List<PasoChecklistInfo>.of(guia.pasos);
    _documentos = List<DocumentoRequisito>.of(guia.documentos);
  }

  void _cambiar(VoidCallback cambio) => setState(() {
        cambio();
        _cambios = true;
      });

  Future<({String titulo, String descripcion, String referencia})?> _dialogo({
    required String encabezado,
    String titulo = '',
    String descripcion = '',
    String? referencia,
  }) {
    final TextEditingController t = TextEditingController(text: titulo);
    final TextEditingController d = TextEditingController(text: descripcion);
    final TextEditingController r =
        TextEditingController(text: referencia ?? '');
    return showDialog<({String titulo, String descripcion, String referencia})>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: Text(encabezado),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('dialogo-titulo'),
                controller: t,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              TextField(
                controller: d,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Descripción'),
              ),
              if (referencia != null)
                TextField(
                  controller: r,
                  decoration:
                      const InputDecoration(labelText: 'Referencia (opcional)'),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (t.text.trim().isEmpty) {
                return;
              }
              Navigator.of(c).pop((
                titulo: t.text.trim(),
                descripcion: d.text.trim(),
                referencia: r.text.trim(),
              ));
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  Future<void> _editarPaso([int? i]) async {
    final PasoChecklistInfo? actual = i == null ? null : _pasos[i];
    final r = await _dialogo(
      encabezado: i == null ? 'Nuevo paso' : 'Editar paso',
      titulo: actual?.titulo ?? '',
      descripcion: actual?.descripcion ?? '',
      referencia: actual?.referencia ?? '',
    );
    if (r == null) {
      return;
    }
    final PasoChecklistInfo paso = PasoChecklistInfo(
      id: actual?.id ??
          idNuevo(r.titulo, _pasos.map((PasoChecklistInfo p) => p.id)),
      titulo: r.titulo,
      descripcion: r.descripcion,
      referencia: r.referencia,
    );
    _cambiar(() => i == null ? _pasos.add(paso) : _pasos[i] = paso);
  }

  Future<void> _editarDocumento([int? i]) async {
    final DocumentoRequisito? actual = i == null ? null : _documentos[i];
    final r = await _dialogo(
      encabezado: i == null ? 'Nuevo documento' : 'Editar documento',
      titulo: actual?.titulo ?? '',
      descripcion: actual?.descripcion ?? '',
    );
    if (r == null) {
      return;
    }
    final DocumentoRequisito doc = DocumentoRequisito(
      id: actual?.id ??
          idNuevo(r.titulo, _documentos.map((DocumentoRequisito d) => d.id)),
      titulo: r.titulo,
      descripcion: r.descripcion,
    );
    _cambiar(() => i == null ? _documentos.add(doc) : _documentos[i] = doc);
  }

  void _mover<T>(List<T> lista, int i, int delta) {
    final int j = i + delta;
    if (j < 0 || j >= lista.length) {
      return;
    }
    _cambiar(() {
      final T x = lista.removeAt(i);
      lista.insert(j, x);
    });
  }

  Future<void> _publicar() async {
    if (_pasos.isEmpty || _documentos.isEmpty) {
      mostrarErrorEnSnackbar(
        context,
        const ValidacionFailure('Debe haber al menos un paso y un documento'),
      );
      return;
    }
    setState(() => _publicando = true);
    try {
      final GuiaTramite guia = ref.read(guiaTramiteProvider);
      await ref
          .read(guiaTramiteProvider.notifier)
          .publicar(guia.copyWith(pasos: _pasos, documentos: _documentos));
      if (!mounted) {
        return;
      }
      setState(() => _cambios = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Guía publicada para todos los alumnos')),
      );
    } on Failure catch (f) {
      if (mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    } finally {
      if (mounted) {
        setState(() => _publicando = false);
      }
    }
  }

  Widget _fila({
    required int numero,
    required String titulo,
    required String subtitulo,
    required VoidCallback onEditar,
    required VoidCallback onSubir,
    required VoidCallback onBajar,
    required VoidCallback onQuitar,
  }) {
    return TarjetaAdmin(
      margen: const EdgeInsets.only(top: 8),
      relleno: const EdgeInsets.fromLTRB(10, 8, 0, 8),
      flecha: false,
      onTap: onEditar,
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 14,
            child: Text('$numero', style: const TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TituloTarjeta(titulo),
                if (subtitulo.isNotEmpty)
                  Text(
                    subtitulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Subir',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_upward_rounded),
            onPressed: onSubir,
          ),
          IconButton(
            tooltip: 'Bajar',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.arrow_downward_rounded),
            onPressed: onBajar,
          ),
          IconButton(
            tooltip: 'Quitar',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.delete_outline_rounded,
              color: Theme.of(context).colorScheme.error,
            ),
            onPressed: onQuitar,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pasos y documentos')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: <Widget>[
          SeccionFormulario(
            icono: Icons.format_list_numbered_rounded,
            titulo: 'Pasos del trámite (${_pasos.length})',
            descripcion: 'Toca uno para editarlo; usa las flechas para '
                'cambiar el orden.',
            children: <Widget>[
              for (int i = 0; i < _pasos.length; i++)
                _fila(
                  numero: i + 1,
                  titulo: _pasos[i].titulo,
                  subtitulo: _pasos[i].descripcion,
                  onEditar: () => _editarPaso(i),
                  onSubir: () => _mover(_pasos, i, -1),
                  onBajar: () => _mover(_pasos, i, 1),
                  onQuitar: () => _cambiar(() => _pasos.removeAt(i)),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _editarPaso(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Agregar paso'),
              ),
            ],
          ),
          SeccionFormulario(
            icono: Icons.description_outlined,
            titulo: 'Documentos (${_documentos.length})',
            descripcion: 'Lo que el alumno debe llevar al trámite.',
            children: <Widget>[
              for (int i = 0; i < _documentos.length; i++)
                _fila(
                  numero: i + 1,
                  titulo: _documentos[i].titulo,
                  subtitulo: _documentos[i].descripcion,
                  onEditar: () => _editarDocumento(i),
                  onSubir: () => _mover(_documentos, i, -1),
                  onBajar: () => _mover(_documentos, i, 1),
                  onQuitar: () => _cambiar(() => _documentos.removeAt(i)),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _editarDocumento(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Agregar documento'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: !_cambios || _publicando ? null : _publicar,
            icon: const Icon(Icons.publish_rounded),
            label: Text(_cambios ? 'Publicar cambios' : 'Sin cambios'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _cambiar(() {
              _pasos = List<PasoChecklistInfo>.of(ChecklistOficialEts.pasos);
              _documentos =
                  List<DocumentoRequisito>.of(ChecklistOficialEts.documentos);
            }),
            icon: const Icon(Icons.restore_rounded),
            label: const Text('Volver al contenido de fábrica'),
          ),
        ],
      ),
    );
  }
}
