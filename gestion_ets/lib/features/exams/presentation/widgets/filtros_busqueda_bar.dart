import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../catalogs/domain/entities/carrera.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';

/// Número de filtros activos distintos de la búsqueda por texto (carrera,
/// semestre, turno, tipo de periodo y fecha). Se muestra en el botón
/// "Filtros".
int contarFiltrosActivos(FiltrosExamen filtros) {
  int total = 0;
  if (filtros.carreraId != null) total++;
  if (filtros.semestre != null) total++;
  if (filtros.turno != null) total++;
  if (filtros.tipoPeriodo != null) total++;
  if (filtros.fecha != null) total++;
  return total;
}

/// Campo de búsqueda del **Buscador Inteligente** con el botón que abre la
/// hoja de filtros. Es de presentación: recibe el estado y notifica cambios.
class CampoBusquedaEts extends StatefulWidget {
  const CampoBusquedaEts({
    super.key,
    required this.filtros,
    required this.onUnidadCambiada,
    required this.onAbrirFiltros,
  });

  final FiltrosExamen filtros;
  final ValueChanged<String> onUnidadCambiada;
  final VoidCallback onAbrirFiltros;

  @override
  State<CampoBusquedaEts> createState() => _CampoBusquedaEtsState();
}

class _CampoBusquedaEtsState extends State<CampoBusquedaEts> {
  late final TextEditingController _unidadCtrl;

  @override
  void initState() {
    super.initState();
    _unidadCtrl =
        TextEditingController(text: widget.filtros.unidadAprendizaje ?? '');
  }

  @override
  void didUpdateWidget(covariant CampoBusquedaEts oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Si los filtros se limpiaron desde fuera, también se vacía el campo.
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
    final int activos = contarFiltrosActivos(widget.filtros);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _unidadCtrl,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Busca tu materia (ej. Cálculo)',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _unidadCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Borrar búsqueda',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _unidadCtrl.clear();
                          widget.onUnidadCambiada('');
                          setState(() {});
                        },
                      ),
              ),
              onChanged: (String texto) {
                widget.onUnidadCambiada(texto);
                setState(() {});
              },
            ),
          ),
          const SizedBox(width: 8),
          Badge(
            isLabelVisible: activos > 0,
            label: Text('$activos'),
            child: IconButton.filledTonal(
              tooltip: 'Filtros',
              icon: const Icon(Icons.tune_rounded),
              onPressed: widget.onAbrirFiltros,
            ),
          ),
        ],
      ),
    );
  }
}

/// Contenido de la hoja de filtros: Fecha, Carrera, Semestre, Turno y Tipo
/// de ETS.
/// De presentación: cada cambio se notifica y se aplica en vivo.
class PanelFiltrosEts extends StatelessWidget {
  const PanelFiltrosEts({
    super.key,
    required this.filtros,
    required this.carreras,
    required this.onCarreraCambiada,
    required this.onSemestreCambiado,
    required this.onTurnoCambiado,
    required this.onTipoPeriodoCambiado,
    required this.onLimpiar,
    this.dias = const <DateTime>[],
    this.onFechaCambiada,
  });

  final FiltrosExamen filtros;
  final List<Carrera> carreras;
  final ValueChanged<String?> onCarreraCambiada;
  final ValueChanged<int?> onSemestreCambiado;
  final ValueChanged<Turno?> onTurnoCambiado;
  final ValueChanged<TipoPeriodoEts?> onTipoPeriodoCambiado;
  final VoidCallback onLimpiar;

  /// Días con exámenes; si está vacío no se muestra el filtro de fecha.
  final List<DateTime> dias;
  final ValueChanged<DateTime?>? onFechaCambiada;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'Filtros',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const Spacer(),
            if (contarFiltrosActivos(filtros) > 0)
              TextButton.icon(
                onPressed: onLimpiar,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                label: const Text('Quitar filtros'),
              ),
          ],
        ),
        if (dias.isNotEmpty && onFechaCambiada != null) ...<Widget>[
          const _Titulo('Fecha'),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final DateTime d in dias)
                ChoiceChip(
                  label: Text(DateFormatter.diaCorto(d)),
                  selected: filtros.fecha != null && filtros.coincideFecha(d),
                  onSelected: (bool sel) => onFechaCambiada!(sel ? d : null),
                ),
            ],
          ),
        ],
        if (carreras.isNotEmpty) ...<Widget>[
          const _Titulo('Carrera'),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final Carrera c in carreras)
                Tooltip(
                  message: c.nombre,
                  child: ChoiceChip(
                    label: Text(c.clave),
                    selected: filtros.carreraId == c.id,
                    onSelected: (bool sel) =>
                        onCarreraCambiada(sel ? c.id : null),
                  ),
                ),
            ],
          ),
        ],
        const _Titulo('Semestre'),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            for (final int s in AppConstants.semestres)
              ChoiceChip(
                label: Text('$s.º'),
                selected: filtros.semestre == s,
                onSelected: (bool sel) => onSemestreCambiado(sel ? s : null),
              ),
          ],
        ),
        const _Titulo('Turno'),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            ChoiceChip(
              avatar: const Icon(Icons.wb_sunny_outlined, size: 18),
              label: const Text('Matutino'),
              selected: filtros.turno == Turno.matutino,
              onSelected: (bool sel) =>
                  onTurnoCambiado(sel ? Turno.matutino : null),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.nights_stay_outlined, size: 18),
              label: const Text('Vespertino'),
              selected: filtros.turno == Turno.vespertino,
              onSelected: (bool sel) =>
                  onTurnoCambiado(sel ? Turno.vespertino : null),
            ),
          ],
        ),
        const _Titulo('Tipo de ETS'),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            ChoiceChip(
              label: const Text('Ordinario'),
              selected: filtros.tipoPeriodo == TipoPeriodoEts.ordinario,
              onSelected: (bool sel) =>
                  onTipoPeriodoCambiado(sel ? TipoPeriodoEts.ordinario : null),
            ),
            ChoiceChip(
              label: const Text('Especial'),
              selected: filtros.tipoPeriodo == TipoPeriodoEts.especial,
              onSelected: (bool sel) =>
                  onTipoPeriodoCambiado(sel ? TipoPeriodoEts.especial : null),
            ),
          ],
        ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        texto,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

/// Filtros activos como chips que se pueden quitar uno por uno.
class ChipsFiltrosActivos extends StatelessWidget {
  const ChipsFiltrosActivos({
    super.key,
    required this.filtros,
    required this.carreras,
    required this.onQuitarCarrera,
    required this.onQuitarSemestre,
    required this.onQuitarTurno,
    required this.onQuitarTipoPeriodo,
    this.onQuitarFecha,
  });

  final FiltrosExamen filtros;
  final List<Carrera> carreras;
  final VoidCallback onQuitarCarrera;
  final VoidCallback onQuitarSemestre;
  final VoidCallback onQuitarTurno;
  final VoidCallback onQuitarTipoPeriodo;
  final VoidCallback? onQuitarFecha;

  @override
  Widget build(BuildContext context) {
    if (contarFiltrosActivos(filtros) == 0) {
      return const SizedBox.shrink();
    }
    String claveCarrera = filtros.carreraId ?? '';
    for (final Carrera c in carreras) {
      if (c.id == filtros.carreraId) {
        claveCarrera = c.clave;
        break;
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: <Widget>[
          if (filtros.fecha != null)
            InputChip(
              avatar: const Icon(Icons.event_rounded, size: 18),
              label: Text(DateFormatter.diaCorto(filtros.fecha!)),
              onDeleted: onQuitarFecha,
            ),
          if (filtros.carreraId != null)
            InputChip(label: Text(claveCarrera), onDeleted: onQuitarCarrera),
          if (filtros.semestre != null)
            InputChip(
              label: Text('${filtros.semestre}.º semestre'),
              onDeleted: onQuitarSemestre,
            ),
          if (filtros.turno != null)
            InputChip(
                label: Text(filtros.turno!.etiqueta), onDeleted: onQuitarTurno),
          if (filtros.tipoPeriodo != null)
            InputChip(
              label: Text(filtros.tipoPeriodo!.etiqueta),
              onDeleted: onQuitarTipoPeriodo,
            ),
        ],
      ),
    );
  }
}
