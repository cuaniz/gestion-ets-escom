import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/admin_ui.dart';
import '../../../../core/widgets/error_view.dart';
import '../../domain/entities/materia_oficial.dart';
import '../providers/calendario_admin_provider.dart';

/// Formulario para **corregir** una materia del calendario oficial u
/// ocultarla. Cada campo muestra el valor oficial debajo; si se deja igual
/// al oficial no cuenta como corrección.
class CorreccionMateriaScreen extends ConsumerStatefulWidget {
  const CorreccionMateriaScreen({super.key, required this.materia});

  final MateriaOficial materia;

  @override
  ConsumerState<CorreccionMateriaScreen> createState() =>
      _CorreccionMateriaScreenState();
}

/// Campos de texto del formulario, en orden.
const List<CampoCorregible> _camposDeTexto = <CampoCorregible>[
  CampoCorregible.fecha,
  CampoCorregible.franjas,
  CampoCorregible.salon,
  CampoCorregible.coordinador,
  CampoCorregible.correo,
  CampoCorregible.proyectoUrl,
  CampoCorregible.guiaUrl,
  CampoCorregible.nota,
];

class _CorreccionMateriaScreenState
    extends ConsumerState<CorreccionMateriaScreen> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  late final Map<CampoCorregible, TextEditingController> _controles;
  late bool? _requiereProyecto;
  late bool _requiereCorreo;
  late bool _oculto;
  bool _guardando = false;

  MateriaOficial get _m => widget.materia;

  @override
  void initState() {
    super.initState();
    _controles = <CampoCorregible, TextEditingController>{
      for (final CampoCorregible c in _camposDeTexto)
        c: TextEditingController(text: _valorVigente(c)),
    };
    _requiereProyecto = _m.valor('requiereProyecto') as bool?;
    _requiereCorreo = _m.valor('requiereCorreo') == true;
    _oculto = _m.oculto;
  }

  @override
  void dispose() {
    for (final TextEditingController c in _controles.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _valorVigente(CampoCorregible c) =>
      c == CampoCorregible.franjas ? _m.horario : _m.texto(c.clave);

  String _valorOficial(CampoCorregible c) => c == CampoCorregible.franjas
      ? (textoDeFranjas(_m.oficial['franjas']).isNotEmpty
          ? textoDeFranjas(_m.oficial['franjas'])
          : (_m.oficial['horarioTexto'] as String? ?? ''))
      : (_m.oficial[c.clave] as String? ?? '');

  /// Lo que quedó en el formulario, con el mismo formato que los datos
  /// oficiales.
  Map<String, Object?> _editado() {
    final String horario = _controles[CampoCorregible.franjas]!.text.trim();
    return <String, Object?>{
      for (final CampoCorregible c in _camposDeTexto)
        if (c != CampoCorregible.franjas) c.clave: _controles[c]!.text.trim(),
      'franjas': horario == _valorOficial(CampoCorregible.franjas)
          ? _m.oficial['franjas']
          : franjasDesdeTexto(horario),
      'requiereProyecto': _requiereProyecto,
      'requiereCorreo': _requiereCorreo,
    };
  }

  String? _validar(CampoCorregible campo, String? valor) {
    final String v = (valor ?? '').trim();
    switch (campo) {
      case CampoCorregible.fecha:
        return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v) &&
                DateTime.tryParse(v) != null
            ? null
            : 'Usa el formato AAAA-MM-DD, p. ej. 2027-01-11';
      case CampoCorregible.franjas:
        return franjasDesdeTexto(v) == null
            ? 'Escribe las horas, p. ej. 8:00 a 10:00 y 14:00 a 16:00'
            : null;
      case CampoCorregible.salon:
        return v.isEmpty ? 'El salón no puede quedar vacío' : null;
      case CampoCorregible.correo:
        return v.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)
            ? null
            : 'Correo no válido';
      case CampoCorregible.proyectoUrl:
      case CampoCorregible.guiaUrl:
        return v.isEmpty || v.startsWith('http://') || v.startsWith('https://')
            ? null
            : 'El enlace debe empezar con https://';
      case CampoCorregible.coordinador:
      case CampoCorregible.nota:
      case CampoCorregible.requiereProyecto:
      case CampoCorregible.requiereCorreo:
        return null;
    }
  }

  Future<void> _elegirFecha() async {
    final TextEditingController control = _controles[CampoCorregible.fecha]!;
    final DateTime inicial = DateTime.tryParse(control.text) ?? DateTime.now();
    final DateTime? elegida = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: DateTime(inicial.year - 1),
      lastDate: DateTime(inicial.year + 2),
    );
    if (elegida != null) {
      control.text = '${elegida.year.toString().padLeft(4, '0')}-'
          '${elegida.month.toString().padLeft(2, '0')}-'
          '${elegida.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) {
      return;
    }
    await _ejecutar(
      () => ref
          .read(calendarioAdminProvider.notifier)
          .guardar(_m, editado: _editado(), oculto: _oculto),
      'Corrección guardada. Los alumnos la verán al actualizar su calendario.',
    );
  }

  Future<void> _restaurar() async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: const Text('Restaurar datos oficiales'),
        content: const Text(
          'Se quitarán todas las correcciones de esta materia y volverá a '
          'mostrarse si estaba oculta.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (confirmar != true) {
      return;
    }
    await _ejecutar(
      () => ref.read(calendarioAdminProvider.notifier).restaurar(_m),
      'Se restauraron los datos oficiales.',
    );
  }

  Future<void> _ejecutar(Future<void> Function() accion, String exito) async {
    setState(() => _guardando = true);
    try {
      await accion();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(exito)));
      // Devuelve el id para que el calendario resalte esta materia.
      Navigator.of(context).pop(_m.id);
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

  /// Un campo de texto corregible, con el dato oficial debajo.
  Widget _campo(CampoCorregible c) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextFormField(
        key: ValueKey<String>('campo-${c.clave}'),
        controller: _controles[c],
        maxLines: c == CampoCorregible.nota ? 5 : 1,
        minLines: 1,
        keyboardType: c == CampoCorregible.correo
            ? TextInputType.emailAddress
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: c.etiqueta,
          helperText:
              'Oficial: ${_valorOficial(c).isEmpty ? '(vacío)' : _valorOficial(c)}',
          helperMaxLines: 3,
          suffixIcon: c == CampoCorregible.fecha
              ? IconButton(
                  tooltip: 'Elegir fecha',
                  icon: const Icon(Icons.calendar_month_outlined),
                  onPressed: _elegirFecha,
                )
              : null,
        ),
        validator: (String? v) => _validar(c, v),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Corregir materia')),
      body: Form(
        key: _formulario,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: <Widget>[
            Text(
              _m.materia,
              style: texto.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(
              '${_m.carrera} · plan ${_m.texto('plan')} · ${_m.texto('periodo')}',
              style:
                  texto.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            SeccionFormulario(
              icono: Icons.visibility_outlined,
              titulo: 'Visibilidad',
              children: <Widget>[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ocultar en la app'),
                  subtitle: const Text(
                    'Los alumnos no la verán (p. ej. si la página la publicó '
                    'por error). El scraper no la vuelve a mostrar.',
                  ),
                  value: _oculto,
                  onChanged: (bool v) => setState(() => _oculto = v),
                ),
              ],
            ),
            SeccionFormulario(
              icono: Icons.event_note_outlined,
              titulo: 'Fecha, horario y salón',
              descripcion: 'Debajo de cada campo se ve el dato oficial.',
              children: <Widget>[
                _campo(CampoCorregible.fecha),
                _campo(CampoCorregible.franjas),
                _campo(CampoCorregible.salon),
              ],
            ),
            SeccionFormulario(
              icono: Icons.person_outline_rounded,
              titulo: 'Coordinador',
              children: <Widget>[
                _campo(CampoCorregible.coordinador),
                _campo(CampoCorregible.correo),
              ],
            ),
            SeccionFormulario(
              icono: Icons.link_rounded,
              titulo: 'Enlaces y nota',
              children: <Widget>[
                _campo(CampoCorregible.proyectoUrl),
                _campo(CampoCorregible.guiaUrl),
                _campo(CampoCorregible.nota),
              ],
            ),
            SeccionFormulario(
              icono: Icons.assignment_outlined,
              titulo: 'Requisitos',
              children: <Widget>[
                const SizedBox(height: 12),
                Text(
                  CampoCorregible.requiereProyecto.etiqueta,
                  style: texto.labelLarge,
                ),
                const SizedBox(height: 6),
                SegmentedButton<int>(
                  segments: const <ButtonSegment<int>>[
                    ButtonSegment<int>(value: 1, label: Text('Sí')),
                    ButtonSegment<int>(value: 0, label: Text('No')),
                    ButtonSegment<int>(value: -1, label: Text('No lo dice')),
                  ],
                  selected: <int>{
                    _requiereProyecto == null
                        ? -1
                        : (_requiereProyecto! ? 1 : 0),
                  },
                  onSelectionChanged: (Set<int> s) => setState(() {
                    _requiereProyecto = s.first == -1 ? null : s.first == 1;
                  }),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(CampoCorregible.requiereCorreo.etiqueta),
                  value: _requiereCorreo,
                  onChanged: (bool v) => setState(() => _requiereCorreo = v),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _guardando ? null : _guardar,
              icon: _guardando
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text('Guardar corrección'),
            ),
            if (_m.tieneCorrecciones || _m.oculto) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _guardando ? null : _restaurar,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Restaurar datos oficiales'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
