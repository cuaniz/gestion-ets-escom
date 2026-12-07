import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../routing/app_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/boton_ver_mas.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../catalogs/domain/entities/carrera.dart';
import '../../../catalogs/presentation/providers/catalogo_provider.dart';
import '../../../export/domain/ics_export_service.dart';
import '../../../export/domain/pdf_export_service.dart';
import '../../../favorites/presentation/providers/favoritos_provider.dart';
import '../../../historial/presentation/historial_screen.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';
import '../providers/examen_search_provider.dart';
import '../widgets/filtros_busqueda_bar.dart';
import '../widgets/lista_materias_agrupadas.dart';
import '../widgets/tabla_resultados_examenes.dart';
import 'examen_detalle_screen.dart';

/// Pantalla de **consulta de la oferta**: buscar exámenes por materia, carrera
/// o semestre, verlos agrupados por materia (o en tabla) y exportar los
/// resultados (PDF / .ics). La convocatoria vigente se muestra en Inicio.
class BusquedaScreen extends ConsumerStatefulWidget {
  const BusquedaScreen({super.key, this.volverArriba});

  /// Avisa cuando hay que regresar al principio de la lista (por ejemplo,
  /// al tocar otra vez "Buscar" en el menú de abajo).
  final Listenable? volverArriba;

  @override
  ConsumerState<BusquedaScreen> createState() => _BusquedaScreenState();
}

class _BusquedaScreenState extends ConsumerState<BusquedaScreen> {
  final ScrollController _scroll = ScrollController();
  bool _mostrarBotonArriba = false;
  bool _vistaTabla = false;
  bool _verTodo = false;

  /// Cuántas materias se ven ("Ver más" agrega otras [tamanoPagina]).
  int _limite = tamanoPagina;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_alScrollear);
    widget.volverArriba?.addListener(_volverArriba);
  }

  @override
  void didUpdateWidget(BusquedaScreen anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.volverArriba != widget.volverArriba) {
      anterior.volverArriba?.removeListener(_volverArriba);
      widget.volverArriba?.addListener(_volverArriba);
    }
  }

  @override
  void dispose() {
    widget.volverArriba?.removeListener(_volverArriba);
    _scroll.removeListener(_alScrollear);
    _scroll.dispose();
    super.dispose();
  }

  void _alScrollear() {
    final bool mostrar = _scroll.hasClients && _scroll.offset > 400;
    if (mostrar != _mostrarBotonArriba) {
      setState(() => _mostrarBotonArriba = mostrar);
    }
  }

  void _volverArriba() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final FiltrosExamen filtros = ref.watch(filtrosBusquedaProvider);
    final FiltrosBusqueda notificadorFiltros =
        ref.read(filtrosBusquedaProvider.notifier);
    final AsyncValue<List<Examen>> resultados =
        ref.watch(resultadosBusquedaProvider);
    final List<Carrera> carreras =
        ref.watch(carrerasCatalogoProvider).valueOrNull ?? const <Carrera>[];
    final Set<String> favoritos =
        ref.watch(ref.watch(favoritosCuentaActivaProvider)).valueOrNull ??
            const <String>{};

    // Al cambiar la búsqueda o un filtro se vuelve a la primera página.
    ref.listen<FiltrosExamen>(filtrosBusquedaProvider, (_, __) {
      if (_limite != tamanoPagina) {
        setState(() => _limite = tamanoPagina);
      }
    });

    ref.listen<AsyncValue<List<Examen>>>(resultadosBusquedaProvider, (
      AsyncValue<List<Examen>>? anterior,
      AsyncValue<List<Examen>> actual,
    ) {
      final Object? error = actual.error;
      if (error is Failure && actual.hasValue) {
        mostrarErrorEnSnackbar(context, error);
      }
    });

    // Al entrar no se lista toda la oferta: primero se pide buscar o elegir
    // semestre/carrera. "Ver toda la oferta" la muestra a quien la quiera.
    final bool mostrarResultados = !filtros.estaVacio || _verTodo;
    final List<Examen> visibles = mostrarResultados
        ? (resultados.valueOrNull ?? const <Examen>[])
        : const <Examen>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Buscar ETS'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Historial de periodos',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistorialScreen()),
            ),
          ),
          if (visibles.isNotEmpty) _menuResultados(context, visibles),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: _mostrarBotonArriba
          ? FloatingActionButton.small(
              tooltip: 'Volver arriba',
              onPressed: _volverArriba,
              child: const Icon(Icons.arrow_upward_rounded),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(resultadosBusquedaProvider.notifier).actualizar(),
        child: ListView(
          controller: _scroll,
          // Espacio para que el botón "Volver arriba" no tape "Ver más".
          padding: const EdgeInsets.only(bottom: 88),
          children: <Widget>[
            CampoBusquedaEts(
              filtros: filtros,
              onUnidadCambiada: notificadorFiltros.escribirUnidadAprendizaje,
              onAbrirFiltros: () => _abrirFiltros(context, carreras),
            ),
            ChipsFiltrosActivos(
              filtros: filtros,
              carreras: carreras,
              onQuitarCarrera: () =>
                  notificadorFiltros.seleccionarCarrera(null),
              onQuitarSemestre: () =>
                  notificadorFiltros.seleccionarSemestre(null),
              onQuitarTurno: () => notificadorFiltros.seleccionarTurno(null),
              onQuitarTipoPeriodo: () =>
                  notificadorFiltros.seleccionarTipoPeriodo(null),
              onQuitarFecha: () => notificadorFiltros.seleccionarFecha(null),
            ),
            const SizedBox(height: 4),
            if (mostrarResultados)
              _seccionResultados(context, ref, resultados, favoritos, filtros)
            else
              _inicioSinBusqueda(context, carreras, resultados),
          ],
        ),
      ),
    );
  }

  /// Estado inicial: accesos rápidos por carrera y semestre en lugar de
  /// soltar toda la oferta de golpe.
  Widget _inicioSinBusqueda(
    BuildContext context,
    List<Carrera> carreras,
    AsyncValue<List<Examen>> resultados,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    final FiltrosBusqueda notificador =
        ref.read(filtrosBusquedaProvider.notifier);
    final List<Examen> todos = resultados.valueOrNull ?? const <Examen>[];
    final int totalMaterias = agruparPorMateria(todos).length;

    Widget titulo(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Text(
            t,
            style: texto.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (carreras.isNotEmpty) ...<Widget>[
          titulo('¿Qué carrera estudias?'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final Carrera c in carreras)
                  ActionChip(
                    avatar: const Icon(Icons.school_outlined, size: 18),
                    label: Text(c.clave),
                    tooltip: c.nombre,
                    onPressed: () => notificador.seleccionarCarrera(c.id),
                  ),
              ],
            ),
          ),
        ],
        titulo('O busca por semestre'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.6,
            children: <Widget>[
              for (final int s in AppConstants.semestres)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => notificador.seleccionarSemestre(s),
                  child: Text(
                    '$s.º',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: <Widget>[
              Icon(Icons.manage_search_rounded,
                  size: 40, color: esquema.outline),
              const SizedBox(height: 8),
              Text(
                'Escribe el nombre de tu materia o elige una opción para ver '
                'sus fechas, horarios y salones.',
                textAlign: TextAlign.center,
                style:
                    texto.bodyMedium?.copyWith(color: esquema.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => setState(() {
                  _verTodo = true;
                  _limite = tamanoPagina;
                }),
                icon: const Icon(Icons.list_alt_rounded),
                label: Text(
                  totalMaterias > 0
                      ? 'Ver toda la oferta ($totalMaterias materias)'
                      : 'Ver toda la oferta',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _abrirFiltros(BuildContext context, List<Carrera> carreras) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Consumer(
            builder: (BuildContext _, WidgetRef refHoja, Widget? __) {
              final FiltrosExamen filtros =
                  refHoja.watch(filtrosBusquedaProvider);
              final FiltrosBusqueda n =
                  refHoja.read(filtrosBusquedaProvider.notifier);
              final int total = refHoja
                      .watch(resultadosBusquedaProvider)
                      .valueOrNull
                      ?.length ??
                  0;
              final List<DateTime> dias =
                  refHoja.watch(diasConExamenesProvider).valueOrNull ??
                      const <DateTime>[];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  PanelFiltrosEts(
                    filtros: filtros,
                    carreras: carreras,
                    onCarreraCambiada: n.seleccionarCarrera,
                    onSemestreCambiado: n.seleccionarSemestre,
                    onTurnoCambiado: n.seleccionarTurno,
                    onTipoPeriodoCambiado: n.seleccionarTipoPeriodo,
                    dias: dias,
                    onFechaCambiada: n.seleccionarFecha,
                    onLimpiar: () {
                      n.seleccionarFecha(null);
                      n.seleccionarCarrera(null);
                      n.seleccionarSemestre(null);
                      n.seleccionarTurno(null);
                      n.seleccionarTipoPeriodo(null);
                    },
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      filtros.estaVacio && !_verTodo
                          ? 'Listo'
                          : 'Ver $total ${total == 1 ? 'horario' : 'horarios'}',
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _seccionResultados(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<Examen>> resultados,
    Set<String> favoritos,
    FiltrosExamen filtros,
  ) {
    return resultados.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: LoadingView(mensaje: 'Buscando exámenes…'),
      ),
      error: (Object error, StackTrace _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: ErrorView(
          mensaje: error is Failure
              ? error.message
              : 'No fue posible cargar los exámenes',
          onReintentar: () =>
              ref.read(resultadosBusquedaProvider.notifier).actualizar(),
        ),
      ),
      data: (List<Examen> examenes) {
        if (examenes.isEmpty) {
          return _estadoVacio(context);
        }
        final List<MateriaOfertada> materias = agruparPorMateria(examenes);
        final int limite = _limite.clamp(0, materias.length);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${materias.length} ${materias.length == 1 ? 'materia' : 'materias'}'
                      ' · ${examenes.length} ${examenes.length == 1 ? 'horario' : 'horarios'}',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  if (filtros.estaVacio && _verTodo)
                    TextButton(
                      onPressed: () => setState(() => _verTodo = false),
                      child: const Text('Ocultar'),
                    ),
                ],
              ),
            ),
            if (_vistaTabla)
              TablaResultadosExamenes(
                examenes: <Examen>[
                  for (final MateriaOfertada m
                      in primerasPorFecha(materias, limite))
                    ...m.opciones,
                ],
                favoritos: favoritos,
                onAlternarFavorito: (Examen examen) {
                  final String? cuentaId = ref.read(idCuentaActivaProvider);
                  if (cuentaId == null) {
                    Navigator.of(context).pushNamed(RutasApp.login);
                    return;
                  }
                  ref
                      .read(favoritosExamenesProvider(cuentaId).notifier)
                      .alternar(examen.id);
                },
                onAbrirDetalle: (Examen examen) =>
                    _abrirDetalle(context, examen),
              )
            else
              ListaMateriasAgrupadas(
                materias: materias,
                limite: limite,
                enMisEts: favoritos,
                onAbrirDetalle: (Examen examen) =>
                    _abrirDetalle(context, examen),
              ),
            BotonVerMas(
              mostrados: limite,
              total: materias.length,
              onVerMas: () => setState(
                () => _limite = siguienteLimite(limite, materias.length),
              ),
            ),
          ],
        );
      },
    );
  }

  void _abrirDetalle(BuildContext context, Examen examen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamenDetalleScreen(examenId: examen.id),
      ),
    );
  }

  Widget _estadoVacio(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      child: Center(
        child: Column(
          children: <Widget>[
            Icon(Icons.search_off_rounded, size: 56, color: esquema.outline),
            const SizedBox(height: 14),
            Text(
              'Sin coincidencias',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Prueba con otra materia, carrera, semestre o turno.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: esquema.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  /// Acciones secundarias sobre los resultados visibles, en un menú ⋮ para
  /// no saturar la barra superior.
  Widget _menuResultados(BuildContext context, List<Examen> examenes) {
    return PopupMenuButton<_AccionResultados>(
      tooltip: 'Más opciones',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (_AccionResultados accion) {
        switch (accion) {
          case _AccionResultados.alternarVista:
            setState(() => _vistaTabla = !_vistaTabla);
          case _AccionResultados.pdf:
            _exportarPdf(context, examenes);
          case _AccionResultados.ics:
            _exportarIcs(context, examenes);
        }
      },
      itemBuilder: (BuildContext _) => <PopupMenuEntry<_AccionResultados>>[
        PopupMenuItem<_AccionResultados>(
          value: _AccionResultados.alternarVista,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              _vistaTabla
                  ? Icons.view_agenda_outlined
                  : Icons.table_chart_outlined,
            ),
            title: Text(_vistaTabla ? 'Ver como tarjetas' : 'Ver como tabla'),
          ),
        ),
        const PopupMenuItem<_AccionResultados>(
          value: _AccionResultados.pdf,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.picture_as_pdf_outlined),
            title: Text('Descargar resultados en PDF'),
          ),
        ),
        const PopupMenuItem<_AccionResultados>(
          value: _AccionResultados.ics,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.event_available_outlined),
            title: Text('Compartir resultados (.ics)'),
          ),
        ),
      ],
    );
  }

  Future<void> _exportarPdf(BuildContext context, List<Examen> examenes) async {
    try {
      await PdfExportService.exportarYCompartir(examenes: examenes);
    } on Exception {
      if (context.mounted) {
        mostrarErrorEnSnackbar(
          context,
          const ServerFailure('No fue posible generar el PDF'),
        );
      }
    }
  }

  Future<void> _exportarIcs(BuildContext context, List<Examen> examenes) async {
    try {
      await IcsExportService.exportarComoArchivo(examenes);
    } on Exception {
      if (context.mounted) {
        mostrarErrorEnSnackbar(
          context,
          const ServerFailure('No fue posible generar el archivo .ics'),
        );
      }
    }
  }
}

enum _AccionResultados { alternarVista, pdf, ics }
