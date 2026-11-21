import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../catalogs/domain/entities/carrera.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';

/// Barra de filtros del **Buscador Inteligente**: Unidad de Aprendizaje,
/// Carrera, Semestre, Turno y Tipo de ETS (Ordinario / Especial).
///
/// Es un widget de presentación — recibe el estado actual y notifica los
/// cambios — para que toda la lógica viva en `FiltrosBusqueda` (Riverpod).
class FiltrosBusquedaBar extends StatefulWidget {
  const FiltrosBusquedaBar({
    super.key,
    required this.filtros,
    required this.carreras,
    required this.onCarreraCambiada,
    required this.onSemestreCambiado,
    required this.onUnidadCambiada,
    required this.onTurnoCambiado,
    required this.onTipoPeriodoCambiado,
    required this.onLimpiar,
  });

  final FiltrosExamen filtros;
  final List<Carrera> carreras;
  final ValueChanged<String?> onCarreraCambiada;
  final ValueChanged<int?> onSemestreCambiado;
  final ValueChanged<String> onUnidadCambiada;
  final ValueChanged<Turno?> onTurnoCambiado;
  final ValueChanged<TipoPeriodoEts?> onTipoPeriodoCambiado;
  final VoidCallback onLimpiar;

  @override
  State<FiltrosBusquedaBar> createState() => _FiltrosBusquedaBarState();
}

class _FiltrosBusquedaBarState extends State<FiltrosBusquedaBar> {
  late final TextEditingController _unidadCtrl;

  @override
  void initState() {
    super.initState();
    _unidadCtrl =
        TextEditingController(text: widget.filtros.unidadAprendizaje ?? '');
  }

  @override
  void didUpdateWidget(covariant FiltrosBusquedaBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String externo = widget.filtros.unidadAprendizaje ?? '';
    if (externo.isEmpty && _unidadCtrl.text.isNotEmpty) {
      _unidadCtrl.clear();
    }
  }

  @override
  void dispose() {
    _unidadCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final FiltrosExamen filtros = widget.filtros;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.search_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Buscar ETS',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                if (!filtros.estaVacio)
                  TextButton.icon(
                    onPressed: widget.onLimpiar,
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                    label: const Text('Limpiar'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _unidadCtrl,
              decoration: const InputDecoration(
                labelText: 'Materia o palabra clave',
                hintText: 'Ej. Cálculo, Bases de Datos…',
                prefixIcon: Icon(Icons.menu_book_rounded),
              ),
              onChanged: widget.onUnidadCambiada,
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints restricciones) {
                final bool angosto = restricciones.maxWidth < 480;
                final List<Widget> selectores = <Widget>[
                  _selectorCarrera(context),
                  _selectorSemestre(context),
                ];
                return angosto
                    ? Column(
                        children: <Widget>[
                          selectores[0],
                          const SizedBox(height: 12),
                          selectores[1],
                        ],
                      )
                    : Row(
                        children: <Widget>[
                          Expanded(child: selectores[0]),
                          const SizedBox(width: 12),
                          Expanded(child: selectores[1]),
                        ],
                      );
              },
            ),
            const SizedBox(height: 12),
            _filaChipsTurnoYPeriodo(context, filtros),
          ],
        ),
      ),
    );
  }

  Widget _filaChipsTurnoYPeriodo(BuildContext context, FiltrosExamen filtros) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        ChoiceChip(
          label: const Text('Matutino'),
          selected: filtros.turno == Turno.matutino,
          onSelected: (bool seleccionado) =>
              widget.onTurnoCambiado(seleccionado ? Turno.matutino : null),
        ),
        ChoiceChip(
          label: const Text('Vespertino'),
          selected: filtros.turno == Turno.vespertino,
          onSelected: (bool seleccionado) =>
              widget.onTurnoCambiado(seleccionado ? Turno.vespertino : null),
        ),
        ChoiceChip(
          label: const Text('Ordinario'),
          selected: filtros.tipoPeriodo == TipoPeriodoEts.ordinario,
          onSelected: (bool seleccionado) => widget.onTipoPeriodoCambiado(
            seleccionado ? TipoPeriodoEts.ordinario : null,
          ),
        ),
        ChoiceChip(
          label: const Text('Especial'),
          selected: filtros.tipoPeriodo == TipoPeriodoEts.especial,
          onSelected: (bool seleccionado) => widget.onTipoPeriodoCambiado(
            seleccionado ? TipoPeriodoEts.especial : null,
          ),
        ),
      ],
    );
  }

  Widget _selectorCarrera(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: widget.filtros.carreraId,
      isExpanded: true,
      menuMaxHeight: 360,
      decoration: const InputDecoration(
        labelText: 'Carrera',
        prefixIcon: Icon(Icons.school_rounded),
      ),
      items: <DropdownMenuItem<String?>>[
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Todas las carreras'),
        ),
        ...widget.carreras.map(
          (Carrera carrera) => DropdownMenuItem<String?>(
            value: carrera.id,
            child: Text(
              '${carrera.clave} — ${carrera.nombre}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: widget.onCarreraCambiada,
    );
  }

  Widget _selectorSemestre(BuildContext context) {
    return DropdownButtonFormField<int?>(
      initialValue: widget.filtros.semestre,
      isExpanded: true,
      menuMaxHeight: 360,
      decoration: const InputDecoration(
        labelText: 'Semestre',
        prefixIcon: Icon(Icons.format_list_numbered_rounded),
      ),
      items: <DropdownMenuItem<int?>>[
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('Todos los semestres'),
        ),
        ...AppConstants.semestres.map(
          (int semestre) => DropdownMenuItem<int?>(
            value: semestre,
            child: Text('$semestre.º semestre'),
          ),
        ),
      ],
      onChanged: widget.onSemestreCambiado,
    );
  }
}
