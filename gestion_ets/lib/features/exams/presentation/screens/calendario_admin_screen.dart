import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../domain/entities/materia_oficial.dart';
import '../providers/calendario_admin_provider.dart';
import 'correccion_materia_screen.dart';

/// Pestaña **Calendario** del panel de administración: las materias del
/// calendario oficial tal como están en la nube. Tocar una abre el
/// formulario para corregirla u ocultarla. No hay altas ni bajas: los
/// exámenes vienen de la página oficial (los carga el scraper).
class CalendarioAdminScreen extends ConsumerStatefulWidget {
  const CalendarioAdminScreen({super.key});

  @override
  ConsumerState<CalendarioAdminScreen> createState() =>
      _CalendarioAdminScreenState();
}

class _CalendarioAdminScreenState extends ConsumerState<CalendarioAdminScreen> {
  String _texto = '';
  bool _soloConCambios = false;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<MateriaOficial>> materias =
        ref.watch(calendarioAdminProvider);
    return materias.when(
      loading: () => const LoadingView(mensaje: 'Cargando calendario…'),
      error: (Object error, StackTrace _) => ErrorView(
        mensaje: error is Failure
            ? error.message
            : 'No fue posible cargar el calendario',
        onReintentar: () => ref.invalidate(calendarioAdminProvider),
      ),
      data: (List<MateriaOficial> todas) {
        final List<MateriaOficial> visibles = filtrarMaterias(
          todas,
          texto: _texto,
          soloConCambios: _soloConCambios,
        );
        final int conCambios = todas
            .where((MateriaOficial m) => m.tieneCorrecciones || m.oculto)
            .length;
        return RefreshIndicator(
          onRefresh: () => ref.refresh(calendarioAdminProvider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Buscar materia',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (String t) => setState(() => _texto = t),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${todas.length} materias en la nube · '
                        '$conCambios con correcciones u ocultas',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    FilterChip(
                      label: const Text('Solo con cambios'),
                      selected: _soloConCambios,
                      onSelected: (bool v) =>
                          setState(() => _soloConCambios = v),
                    ),
                  ],
                ),
              ),
              if (todas.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Todavía no hay calendario en la nube. Se carga solo '
                    'cuando el scraper lee la página oficial.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final MateriaOficial m in visibles) _FilaMateria(materia: m),
            ],
          ),
        );
      },
    );
  }
}

class _FilaMateria extends StatelessWidget {
  const _FilaMateria({required this.materia});

  final MateriaOficial materia;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return ListTile(
      title: Text(
        materia.materia,
        style: materia.oculto
            ? TextStyle(
                color: esquema.outline,
                decoration: TextDecoration.lineThrough,
              )
            : null,
      ),
      subtitle: Text(
        '${materia.carrera} · ${materia.fecha} · ${materia.horario} · '
        'Salón ${materia.salon}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Wrap(
        spacing: 4,
        children: <Widget>[
          if (materia.tieneCorrecciones)
            Tooltip(
              message: 'Corregida',
              child: Icon(Icons.edit_note_rounded, color: esquema.primary),
            ),
          if (materia.oculto)
            Tooltip(
              message: 'Oculta en la app',
              child: Icon(Icons.visibility_off_outlined, color: esquema.error),
            ),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CorreccionMateriaScreen(materia: materia),
        ),
      ),
    );
  }
}
