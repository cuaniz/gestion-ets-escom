import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../domain/entities/elegibilidad.dart';
import '../../domain/entities/ets_proceso_models.dart';
import '../providers/ets_proceso_provider.dart';
import 'guia_contenido_admin_screen.dart' show idNuevo;

/// Editor del **verificador de elegibilidad**: preguntas de sí o no y reglas
/// (se revisan en orden y gana la primera que coincide). Se publica para
/// todos junto con la guía (`contenido/guia`).
class ElegibilidadAdminScreen extends ConsumerStatefulWidget {
  const ElegibilidadAdminScreen({super.key});

  @override
  ConsumerState<ElegibilidadAdminScreen> createState() =>
      _ElegibilidadAdminScreenState();
}

class _ElegibilidadAdminScreenState
    extends ConsumerState<ElegibilidadAdminScreen> {
  late List<PreguntaElegibilidad> _preguntas;
  late List<ReglaElegibilidad> _reglas;
  bool _cambios = false;
  bool _publicando = false;

  @override
  void initState() {
    super.initState();
    _cargar(ref.read(guiaTramiteProvider).elegibilidad);
  }

  void _cargar(ReglasElegibilidad r) {
    _preguntas = List<PreguntaElegibilidad>.of(r.preguntas);
    _reglas = List<ReglaElegibilidad>.of(r.reglas);
  }

  void _cambiar(VoidCallback cambio) => setState(() {
        cambio();
        _cambios = true;
      });

  void _mover<T>(List<T> lista, int i, int delta) {
    final int j = i + delta;
    if (j < 0 || j >= lista.length) {
      return;
    }
    _cambiar(() => lista.insert(j, lista.removeAt(i)));
  }

  Future<void> _editarPregunta([int? i]) async {
    final PreguntaElegibilidad? actual = i == null ? null : _preguntas[i];
    final TextEditingController texto =
        TextEditingController(text: actual?.texto ?? '');
    final TextEditingController ayuda =
        TextEditingController(text: actual?.ayuda ?? '');
    final bool? aceptar = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: Text(i == null ? 'Nueva pregunta' : 'Editar pregunta'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('pregunta-texto'),
                controller: texto,
                decoration: const InputDecoration(
                  labelText: 'Pregunta (de sí o no)',
                ),
              ),
              TextField(
                controller: ayuda,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Ayuda (opcional)',
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (texto.text.trim().isNotEmpty) {
                Navigator.of(c).pop(true);
              }
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
    if (aceptar != true) {
      return;
    }
    final PreguntaElegibilidad pregunta = PreguntaElegibilidad(
      id: actual?.id ??
          idNuevo(texto.text, _preguntas.map((PreguntaElegibilidad p) => p.id)),
      texto: texto.text.trim(),
      ayuda: ayuda.text.trim(),
    );
    _cambiar(() => i == null ? _preguntas.add(pregunta) : _preguntas[i] = pregunta);
  }

  /// Al quitar una pregunta también se quita de las condiciones.
  void _quitarPregunta(int i) {
    final String id = _preguntas[i].id;
    _cambiar(() {
      _preguntas.removeAt(i);
      _reglas = <ReglaElegibilidad>[
        for (final ReglaElegibilidad r in _reglas)
          r.copyWith(
            cuando: Map<String, bool>.of(r.cuando)..remove(id),
          ),
      ];
    });
  }

  Future<void> _editarRegla([int? i]) async {
    if (_preguntas.isEmpty) {
      mostrarErrorEnSnackbar(
        context,
        const ValidacionFailure('Primero agrega al menos una pregunta'),
      );
      return;
    }
    final ReglaElegibilidad? regla =
        await Navigator.of(context).push<ReglaElegibilidad>(
      MaterialPageRoute<ReglaElegibilidad>(
        builder: (_) => ReglaElegibilidadFormScreen(
          preguntas: _preguntas,
          documentos: ref.read(guiaTramiteProvider).documentos,
          regla: i == null ? null : _reglas[i],
        ),
      ),
    );
    if (regla != null) {
      _cambiar(() => i == null ? _reglas.add(regla) : _reglas[i] = regla);
    }
  }

  String _resumenCondiciones(ReglaElegibilidad r) => <String>[
        for (final PreguntaElegibilidad p in _preguntas)
          if (r.cuando.containsKey(p.id))
            '${p.texto} ${r.cuando[p.id]! ? 'Sí' : 'No'}',
      ].join(' · ');

  Future<void> _publicar() async {
    final ReglasElegibilidad nuevas =
        ReglasElegibilidad(preguntas: _preguntas, reglas: _reglas);
    final String? error = nuevas.validar();
    if (error != null) {
      mostrarErrorEnSnackbar(context, ValidacionFailure(error));
      return;
    }
    setState(() => _publicando = true);
    try {
      final GuiaTramite guia = ref.read(guiaTramiteProvider);
      await ref
          .read(guiaTramiteProvider.notifier)
          .publicar(guia.copyWith(elegibilidad: nuevas));
      if (!mounted) {
        return;
      }
      setState(() => _cambios = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verificador publicado para todos')),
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

  Widget _botones({
    required VoidCallback onSubir,
    required VoidCallback onBajar,
    required VoidCallback onQuitar,
  }) =>
      Wrap(
        children: <Widget>[
          IconButton(
            tooltip: 'Subir',
            icon: const Icon(Icons.arrow_upward_rounded),
            onPressed: onSubir,
          ),
          IconButton(
            tooltip: 'Bajar',
            icon: const Icon(Icons.arrow_downward_rounded),
            onPressed: onBajar,
          ),
          IconButton(
            tooltip: 'Quitar',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: onQuitar,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final TextTheme texto = Theme.of(context).textTheme;
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Verificador de elegibilidad')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text('Preguntas', style: texto.titleMedium)),
              TextButton.icon(
                onPressed: () => _editarPregunta(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Agregar'),
              ),
            ],
          ),
          Text(
            'Se hacen en este orden y solo las que cambian el resultado.',
            style: texto.bodySmall,
          ),
          for (int i = 0; i < _preguntas.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_preguntas[i].texto),
              subtitle: _preguntas[i].ayuda.isEmpty
                  ? null
                  : Text(_preguntas[i].ayuda, maxLines: 2),
              onTap: () => _editarPregunta(i),
              trailing: _botones(
                onSubir: () => _mover(_preguntas, i, -1),
                onBajar: () => _mover(_preguntas, i, 1),
                onQuitar: () => _quitarPregunta(i),
              ),
            ),
          const Divider(height: 32),
          Row(
            children: <Widget>[
              Expanded(child: Text('Reglas', style: texto.titleMedium)),
              TextButton.icon(
                onPressed: () => _editarRegla(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Agregar'),
              ),
            ],
          ),
          Text(
            'Se revisan de arriba hacia abajo; gana la primera que coincide. '
            'Si ninguna coincide se pide consultar a Gestión Escolar.',
            style: texto.bodySmall,
          ),
          for (int i = 0; i < _reglas.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                _reglas[i].elegible
                    ? Icons.verified_rounded
                    : Icons.block_rounded,
                color: _reglas[i].elegible ? esquema.primary : esquema.error,
              ),
              title: Text('${i + 1}. ${_reglas[i].titulo}'),
              subtitle: Text(
                _reglas[i].cuando.isEmpty
                    ? 'Sin condiciones (agrega al menos una)'
                    : 'Si: ${_resumenCondiciones(_reglas[i])}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => _editarRegla(i),
              trailing: _botones(
                onSubir: () => _mover(_reglas, i, -1),
                onBajar: () => _mover(_reglas, i, 1),
                onQuitar: () => _cambiar(() => _reglas.removeAt(i)),
              ),
            ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: !_cambios || _publicando ? null : _publicar,
            icon: const Icon(Icons.publish_rounded),
            label: Text(_cambios ? 'Publicar cambios' : 'Sin cambios'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () =>
                _cambiar(() => _cargar(ReglasElegibilidad.porDefecto())),
            icon: const Icon(Icons.restore_rounded),
            label: const Text('Volver a las reglas de fábrica'),
          ),
        ],
      ),
    );
  }
}

/// Formulario de una regla: qué respuestas la activan, si puede presentar,
/// los textos del resultado y los documentos que necesita.
class ReglaElegibilidadFormScreen extends StatefulWidget {
  const ReglaElegibilidadFormScreen({
    super.key,
    required this.preguntas,
    required this.documentos,
    this.regla,
  });

  final List<PreguntaElegibilidad> preguntas;
  final List<DocumentoRequisito> documentos;
  final ReglaElegibilidad? regla;

  @override
  State<ReglaElegibilidadFormScreen> createState() =>
      _ReglaElegibilidadFormScreenState();
}

class _ReglaElegibilidadFormScreenState
    extends State<ReglaElegibilidadFormScreen> {
  late final TextEditingController _titulo =
      TextEditingController(text: widget.regla?.titulo ?? '');
  late final TextEditingController _detalle =
      TextEditingController(text: widget.regla?.detalle ?? '');
  late final TextEditingController _recomendacion =
      TextEditingController(text: widget.regla?.recomendacion ?? '');
  late final Map<String, bool> _cuando =
      Map<String, bool>.of(widget.regla?.cuando ?? const <String, bool>{});
  late final Set<String> _documentos =
      Set<String>.of(widget.regla?.documentos ?? const <String>[]);
  late bool _elegible = widget.regla?.elegible ?? true;
  String? _error;

  @override
  void dispose() {
    _titulo.dispose();
    _detalle.dispose();
    _recomendacion.dispose();
    super.dispose();
  }

  void _guardar() {
    if (_titulo.text.trim().isEmpty) {
      setState(() => _error = 'Escribe el título del resultado');
      return;
    }
    if (_cuando.isEmpty) {
      setState(() => _error = 'Elige la respuesta de al menos una pregunta');
      return;
    }
    Navigator.of(context).pop(
      ReglaElegibilidad(
        cuando: <String, bool>{
          for (final PreguntaElegibilidad p in widget.preguntas)
            if (_cuando.containsKey(p.id)) p.id: _cuando[p.id]!,
        },
        elegible: _elegible,
        titulo: _titulo.text.trim(),
        detalle: _detalle.text.trim(),
        recomendacion: _recomendacion.text.trim(),
        documentos: <String>[
          for (final DocumentoRequisito d in widget.documentos)
            if (_documentos.contains(d.id)) d.id,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme texto = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.regla == null ? 'Nueva regla' : 'Editar regla'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          Text('Cuándo aplica', style: texto.titleMedium),
          for (final PreguntaElegibilidad p in widget.preguntas)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(p.texto),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    key: ValueKey<String>('condicion-${p.id}'),
                    segments: const <ButtonSegment<String>>[
                      ButtonSegment<String>(value: 'si', label: Text('Sí')),
                      ButtonSegment<String>(value: 'no', label: Text('No')),
                      ButtonSegment<String>(
                        value: 'igual',
                        label: Text('Da igual'),
                      ),
                    ],
                    selected: <String>{
                      switch (_cuando[p.id]) {
                        true => 'si',
                        false => 'no',
                        null => 'igual',
                      },
                    },
                    onSelectionChanged: (Set<String> v) => setState(() {
                      switch (v.first) {
                        case 'si':
                          _cuando[p.id] = true;
                        case 'no':
                          _cuando[p.id] = false;
                        default:
                          _cuando.remove(p.id);
                      }
                    }),
                  ),
                ],
              ),
            ),
          const Divider(height: 32),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Puede presentar'),
            value: _elegible,
            onChanged: (bool v) => setState(() => _elegible = v),
          ),
          TextField(
            key: const ValueKey<String>('regla-titulo'),
            controller: _titulo,
            decoration: const InputDecoration(labelText: 'Título del resultado'),
          ),
          TextField(
            controller: _detalle,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Explicación'),
          ),
          TextField(
            controller: _recomendacion,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Qué hacer'),
          ),
          const SizedBox(height: 16),
          Text('Documentos que necesita', style: texto.titleMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final DocumentoRequisito d in widget.documentos)
                FilterChip(
                  label: Text(d.titulo),
                  selected: _documentos.contains(d.id),
                  onSelected: (bool v) => setState(
                    () => v ? _documentos.add(d.id) : _documentos.remove(d.id),
                  ),
                ),
            ],
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _guardar,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Guardar regla'),
          ),
        ],
      ),
    );
  }
}
