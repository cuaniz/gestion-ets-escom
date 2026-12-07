import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/widgets/admin_ui.dart';
import '../../../core/widgets/campo_fecha.dart';
import '../../../core/widgets/error_view.dart';
import '../../exams/domain/entities/examen.dart' show TipoPeriodoEts;
import '../domain/entities/periodo_ets.dart';
import 'periodos_provider.dart';

/// Alta o edición de un periodo. En uno existente solo se editan las fechas
/// del trámite; el semestre y el tipo no cambian (son su identificador).
class PeriodoFormScreen extends ConsumerStatefulWidget {
  const PeriodoFormScreen({super.key, this.periodo});

  /// `null` = periodo nuevo.
  final PeriodoEts? periodo;

  @override
  ConsumerState<PeriodoFormScreen> createState() => _PeriodoFormScreenState();
}

class _PeriodoFormScreenState extends ConsumerState<PeriodoFormScreen> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  late final TextEditingController _semestre;
  late TipoPeriodoEts _tipo;
  DateTime? _inscripcionInicio;
  DateTime? _inscripcionFin;
  DateTime? _aplicacionInicio;
  DateTime? _aplicacionFin;
  bool _guardando = false;

  bool get _esNuevo => widget.periodo == null;

  @override
  void initState() {
    super.initState();
    final PeriodoEts? p = widget.periodo;
    _semestre = TextEditingController(text: p?.periodo ?? '');
    _tipo = p?.tipoPeriodo ?? TipoPeriodoEts.ordinario;
    _inscripcionInicio = p?.inscripcionInicio;
    _inscripcionFin = p?.inscripcionFin;
    _aplicacionInicio = p?.aplicacionInicio;
    _aplicacionFin = p?.aplicacionFin;
  }

  @override
  void dispose() {
    _semestre.dispose();
    super.dispose();
  }

  PeriodoEts _resultado() {
    final PeriodoEts base = widget.periodo ??
        PeriodoEts(periodo: _semestre.text.trim(), tipoPeriodo: _tipo);
    return base.conFechas(
      inscripcionInicio: _inscripcionInicio,
      inscripcionFin: _inscripcionFin,
      aplicacionInicio: _aplicacionInicio,
      aplicacionFin: _aplicacionFin,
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
    final PeriodoEts periodo = _resultado();
    final List<PeriodoEts> existentes =
        ref.read(periodosAdminProvider).valueOrNull ?? const <PeriodoEts>[];
    if (_esNuevo && existentes.any((PeriodoEts p) => p.id == periodo.id)) {
      mostrarErrorEnSnackbar(
        context,
        const ValidacionFailure(
            'Ese periodo ya existe; edítalo desde la lista'),
      );
      return;
    }
    await _ejecutar(
      () => ref.read(periodosAdminProvider.notifier).guardar(periodo),
      'Periodo guardado',
    );
  }

  Future<void> _eliminar() async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: const Text('Borrar periodo'),
        content: Text('¿Borrar ${widget.periodo!.nombre}?'),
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
        () =>
            ref.read(periodosAdminProvider.notifier).eliminar(widget.periodo!),
        'Periodo borrado',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final PeriodoEts? p = widget.periodo;
    final String? errorFechas = validarFechasPeriodo(_resultado());
    return Scaffold(
      appBar: AppBar(
          title: Text(_esNuevo ? 'Nuevo periodo' : 'Fechas del periodo')),
      body: Form(
        key: _formulario,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: <Widget>[
            if (_esNuevo)
              SeccionFormulario(
                icono: Icons.date_range_outlined,
                titulo: 'Periodo',
                children: <Widget>[
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey<String>('campo-semestre'),
                    controller: _semestre,
                    decoration: const InputDecoration(
                      labelText: 'Semestre',
                      hintText: 'p. ej. 2027-1',
                    ),
                    validator: (String? v) => esPeriodoValido(v ?? '')
                        ? null
                        : 'Escribe el semestre como 2027-1 o 2027-2',
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<TipoPeriodoEts>(
                    segments: const <ButtonSegment<TipoPeriodoEts>>[
                      ButtonSegment<TipoPeriodoEts>(
                        value: TipoPeriodoEts.ordinario,
                        label: Text('Ordinario'),
                      ),
                      ButtonSegment<TipoPeriodoEts>(
                        value: TipoPeriodoEts.especial,
                        label: Text('Especial'),
                      ),
                    ],
                    selected: <TipoPeriodoEts>{_tipo},
                    onSelectionChanged: (Set<TipoPeriodoEts> s) =>
                        setState(() => _tipo = s.first),
                  ),
                ],
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      p!.nombre,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (p.titulo.isNotEmpty) Text(p.titulo),
                    EtiquetasTarjeta(
                      etiquetas: <Widget>[
                        if (p.vigente)
                          const EtiquetaEstado(
                            texto: 'Vigente',
                            icono: Icons.check_circle_outline_rounded,
                          ),
                        EtiquetaDato(
                          icono: Icons.menu_book_outlined,
                          texto: p.tieneExamenes
                              ? '${p.totalMaterias} materias de la página oficial'
                              : 'Todavía sin materias de la página oficial',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            SeccionFormulario(
              icono: Icons.how_to_reg_outlined,
              titulo: 'Inscripción',
              children: <Widget>[
                const SizedBox(height: 12),
                CampoFecha(
                  etiqueta: 'Inicio de inscripción',
                  valor: _inscripcionInicio,
                  onCambio: (DateTime? d) =>
                      setState(() => _inscripcionInicio = d),
                ),
                const SizedBox(height: 8),
                CampoFecha(
                  etiqueta: 'Fin de inscripción',
                  valor: _inscripcionFin,
                  onCambio: (DateTime? d) =>
                      setState(() => _inscripcionFin = d),
                ),
              ],
            ),
            SeccionFormulario(
              icono: Icons.edit_calendar_outlined,
              titulo: 'Aplicación de exámenes',
              children: <Widget>[
                const SizedBox(height: 12),
                CampoFecha(
                  etiqueta: 'Primer día de exámenes',
                  valor: _aplicacionInicio,
                  onCambio: (DateTime? d) =>
                      setState(() => _aplicacionInicio = d),
                ),
                const SizedBox(height: 8),
                CampoFecha(
                  etiqueta: 'Último día de exámenes',
                  valor: _aplicacionFin,
                  onCambio: (DateTime? d) => setState(() => _aplicacionFin = d),
                ),
              ],
            ),
            if (errorFechas != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                errorFechas,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _guardando || errorFechas != null ? null : _guardar,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar'),
            ),
            if (!_esNuevo && !p!.tieneExamenes) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _guardando ? null : _eliminar,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Borrar periodo'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
