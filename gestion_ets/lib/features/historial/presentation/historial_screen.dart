import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/launcher_helper.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../dashboard/domain/estadisticas_dashboard.dart' show ConteoPorEtiqueta;
import '../../dashboard/presentation/widgets/barra_estadistica.dart';
import '../../exams/domain/entities/examen.dart';
import '../../periodos/domain/entities/periodo_ets.dart';
import '../domain/estadisticas_periodo.dart';
import 'historial_provider.dart';

/// **Historial de ETS** (F2.5): calendarios de periodos pasados y
/// estadísticas (materias por periodo, coordinadores frecuentes y materias
/// que piden proyecto). La ven todos, también los invitados. Necesita
/// internet porque lee de Firestore.
class HistorialScreen extends ConsumerStatefulWidget {
  const HistorialScreen({super.key});

  @override
  ConsumerState<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends ConsumerState<HistorialScreen> {
  String? _periodoId;
  String _filtro = '';

  /// Al entrar se muestra el periodo vigente (o el más reciente).
  String _elegido(List<PeriodoEts> periodos) {
    if (_periodoId != null &&
        periodos.any((PeriodoEts p) => p.id == _periodoId)) {
      return _periodoId!;
    }
    return periodos
        .firstWhere((PeriodoEts p) => p.vigente, orElse: () => periodos.first)
        .id;
  }

  Future<void> _refrescar() async {
    ref.invalidate(periodosHistorialProvider);
    if (_periodoId != null) {
      ref.invalidate(examenesHistorialProvider(_periodoId!));
    }
    await ref.read(periodosHistorialProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<PeriodoEts>> periodos =
        ref.watch(periodosHistorialProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Historial de ETS')),
      body: periodos.when(
        loading: () => const LoadingView(mensaje: 'Cargando periodos…'),
        error: (Object e, StackTrace _) => ErrorView(
          mensaje: e is Failure
              ? e.message
              : 'No fue posible cargar el historial',
          onReintentar: () => ref.invalidate(periodosHistorialProvider),
        ),
        data: (List<PeriodoEts> lista) {
          final List<PeriodoEts> conDatos =
              lista.where((PeriodoEts p) => p.tieneExamenes).toList();
          if (conDatos.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Todavía no hay calendarios guardados.'),
              ),
            );
          }
          final String id = _elegido(conDatos);
          return RefreshIndicator(
            onRefresh: _refrescar,
            child: _ContenidoPeriodo(
              periodos: conDatos,
              periodoId: id,
              filtro: _filtro,
              onPeriodo: (String nuevo) => setState(() {
                _periodoId = nuevo;
                _filtro = '';
              }),
              onFiltro: (String t) => setState(() => _filtro = t),
            ),
          );
        },
      ),
    );
  }
}

/// Un renglón de la lista del calendario: encabezado de día o examen.
sealed class _Fila {}

class _FilaDia extends _Fila {
  _FilaDia(this.dia);
  final DateTime dia;
}

class _FilaExamen extends _Fila {
  _FilaExamen(this.examen);
  final Examen examen;
}

class _ContenidoPeriodo extends ConsumerWidget {
  const _ContenidoPeriodo({
    required this.periodos,
    required this.periodoId,
    required this.filtro,
    required this.onPeriodo,
    required this.onFiltro,
  });

  final List<PeriodoEts> periodos;
  final String periodoId;
  final String filtro;
  final ValueChanged<String> onPeriodo;
  final ValueChanged<String> onFiltro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final AsyncValue<List<Examen>> examenes =
        ref.watch(examenesHistorialProvider(periodoId));

    final List<Widget> cabecera = <Widget>[
      _tarjeta(
        context,
        titulo: 'Materias por periodo',
        hijo: _barras(
          <ConteoPorEtiqueta>[
            for (final PeriodoEts p in periodos.take(8))
              ConteoPorEtiqueta(etiqueta: p.nombre, total: p.totalMaterias),
          ],
          esquema.primary,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: DropdownButtonFormField<String>(
          key: const ValueKey<String>('selector-periodo'),
          initialValue: periodoId,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Periodo',
            border: OutlineInputBorder(),
          ),
          items: <DropdownMenuItem<String>>[
            for (final PeriodoEts p in periodos)
              DropdownMenuItem<String>(
                value: p.id,
                child: Text(
                  p.vigente ? '${p.nombre} (vigente)' : p.nombre,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (String? v) {
            if (v != null) onPeriodo(v);
          },
        ),
      ),
    ];

    final List<Examen>? datos = examenes.valueOrNull;
    if (datos == null) {
      cabecera.add(
        examenes.hasError
            ? ErrorView(
                mensaje: examenes.error is Failure
                    ? (examenes.error! as Failure).message
                    : 'No fue posible cargar el periodo',
                onReintentar: () =>
                    ref.invalidate(examenesHistorialProvider(periodoId)),
              )
            : const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: LoadingView(mensaje: 'Descargando el periodo…'),
              ),
      );
      return ListView(children: cabecera);
    }

    final EstadisticasPeriodo est = EstadisticasPeriodo.calcular(datos);
    final List<MateriaDelPeriodo> conProyecto = est.conProyecto;
    cabecera.addAll(<Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            Chip(label: Text('${est.materias.length} materias')),
            Chip(label: Text('${est.totalHorarios} horarios')),
            Chip(label: Text('${conProyecto.length} piden proyecto')),
            Chip(label: Text('${est.totalPidenCorreo} piden correo')),
          ],
        ),
      ),
      _tarjeta(
        context,
        titulo: 'Materias por carrera',
        hijo: _barras(est.materiasPorCarrera, esquema.tertiary),
      ),
      _tarjeta(
        context,
        titulo: 'Coordinadores frecuentes',
        subtitulo: 'Con más materias a su cargo en este periodo',
        hijo: _barras(est.coordinadoresFrecuentes, esquema.secondary),
      ),
      Card(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: ExpansionTile(
          leading: const Icon(Icons.assignment_outlined),
          title: Text('Materias que piden proyecto (${conProyecto.length})'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: <Widget>[
            if (conProyecto.isEmpty)
              const Text('Ninguna en este periodo.')
            else
              for (final MateriaDelPeriodo m in conProyecto)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(m.materia),
                  subtitle: Text(
                    m.coordinador.isEmpty
                        ? m.carreraId
                        : '${m.carreraId} · ${m.coordinador}',
                  ),
                ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(
          'Calendario del periodo',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          key: ValueKey<String>('filtro-$periodoId'),
          onChanged: onFiltro,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Buscar materia',
            border: OutlineInputBorder(),
          ),
        ),
      ),
    ]);

    // Lista por día (como el buscador), solo con lo que coincide.
    final List<_Fila> filas = <_Fila>[];
    DateTime? diaActual;
    for (final Examen e in filtrarPorMateria(datos, filtro)) {
      final DateTime dia = DateTime(e.fecha.year, e.fecha.month, e.fecha.day);
      if (dia != diaActual) {
        filas.add(_FilaDia(dia));
        diaActual = dia;
      }
      filas.add(_FilaExamen(e));
    }
    if (filas.isEmpty) {
      cabecera.add(const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('Ninguna materia coincide.')),
      ));
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 28),
      itemCount: cabecera.length + filas.length,
      itemBuilder: (BuildContext context, int i) {
        if (i < cabecera.length) {
          return cabecera[i];
        }
        return switch (filas[i - cabecera.length]) {
          _FilaDia(:final DateTime dia) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                _capitalizar(DateFormatter.fechaLarga(dia)),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: esquema.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          _FilaExamen(:final Examen examen) => _filaExamen(context, examen),
        };
      },
    );
  }

  Widget _filaExamen(BuildContext context, Examen e) {
    final DateTime fin =
        e.fecha.add(const Duration(hours: AppConstants.duracionExamenHoras));
    final bool pideProyecto = e.requiereProyecto ?? e.tieneProyecto;
    return ListTile(
      title: Text('${e.unidadAprendizaje} (${e.carreraId})'),
      subtitle: Text(
        '${DateFormatter.hora(e.fecha)}–${DateFormatter.hora(fin)} · '
        'Salón ${e.salonNombre}'
        '${e.profesorEvaluador.isEmpty ? '' : '\n${e.profesorEvaluador}'}',
      ),
      isThreeLine: e.profesorEvaluador.isNotEmpty,
      trailing: pideProyecto
          ? const Tooltip(
              message: 'Pidió proyecto',
              child: Icon(Icons.assignment_outlined),
            )
          : null,
      onTap: () => _verDetalle(context, e),
    );
  }

  void _verDetalle(BuildContext context, Examen e) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                e.unidadAprendizaje,
                style: Theme.of(c)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text('${e.carreraNombre}${e.plan.isEmpty ? '' : ' · plan ${e.plan}'}'),
              Text(_capitalizar(DateFormatter.fechaLarga(e.fecha))),
              Text('${e.turno.etiqueta} · Salón ${e.salonNombre}'),
              if (e.profesorEvaluador.isNotEmpty)
                Text('Coordinador: ${e.profesorEvaluador}'),
              if (e.coordinadorCorreo.isNotEmpty) Text(e.coordinadorCorreo),
              if (e.tieneNota) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  'Nota del profesor',
                  style: Theme.of(c)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(e.notaProfesor),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  if (e.tieneProyecto)
                    OutlinedButton.icon(
                      onPressed: () => _abrir(c, e.proyectoUrl),
                      icon: const Icon(Icons.assignment_outlined),
                      label: const Text('Proyecto'),
                    ),
                  if (e.tieneGuia)
                    OutlinedButton.icon(
                      onPressed: () => _abrir(c, e.guiaUrl),
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('Guía'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _abrir(BuildContext context, String url) async {
    try {
      await LauncherHelper.abrirUrl(url);
    } on Failure catch (f) {
      if (context.mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }

  Widget _tarjeta(
    BuildContext context, {
    required String titulo,
    String? subtitulo,
    required Widget hijo,
  }) =>
      Card(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                titulo,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (subtitulo != null)
                Text(subtitulo, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              hijo,
            ],
          ),
        ),
      );

  Widget _barras(List<ConteoPorEtiqueta> conteos, Color color) {
    if (conteos.isEmpty) {
      return const Text('Sin datos');
    }
    final int maximo = conteos
        .map((ConteoPorEtiqueta c) => c.total)
        .reduce((int a, int b) => a > b ? a : b);
    return Column(
      children: <Widget>[
        for (final ConteoPorEtiqueta c in conteos)
          BarraEstadistica(conteo: c, maximo: maximo, color: color),
      ],
    );
  }

  static String _capitalizar(String t) =>
      t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';
}
