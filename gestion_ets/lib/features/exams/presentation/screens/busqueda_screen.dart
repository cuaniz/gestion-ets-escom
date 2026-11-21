import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/marca_ipn.dart';
import '../../../catalogs/domain/entities/carrera.dart';
import '../../../catalogs/presentation/providers/catalogo_provider.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../export/domain/ics_export_service.dart';
import '../../../export/domain/pdf_export_service.dart';
import '../../../favorites/presentation/providers/favoritos_provider.dart';
import '../../domain/entities/examen.dart';
import '../../domain/repositories/examen_repository.dart';
import '../providers/examen_search_provider.dart';
import '../widgets/filtros_busqueda_bar.dart';
import '../widgets/lista_resultados_examenes.dart';
import '../widgets/tabla_resultados_examenes.dart';
import 'examen_detalle_screen.dart';

/// Pantalla principal de **consulta**: buscar exámenes, alternar entre vista de
/// tarjetas o tabla dinámica, consultar la convocatoria vigente y exportar el
/// calendario (PDF / .ics).
class BusquedaScreen extends ConsumerStatefulWidget {
  const BusquedaScreen({super.key, this.onIrAGuia});

  final VoidCallback? onIrAGuia;

  @override
  ConsumerState<BusquedaScreen> createState() => _BusquedaScreenState();
}

class _BusquedaScreenState extends ConsumerState<BusquedaScreen> {
  final ScrollController _scroll = ScrollController();
  bool _mostrarBotonArriba = false;
  bool _vistaTabla = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_alScrollear);
  }

  @override
  void dispose() {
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
    final AsyncValue<List<Carrera>> carrerasAsync =
        ref.watch(carrerasCatalogoProvider);
    final ConvocatoriaEts convocatoria = ref.watch(convocatoriaEtsProvider);
    final Set<String> favoritos =
        ref.watch(favoritosExamenesProvider).valueOrNull ?? const <String>{};
    final Map<String, SeguimientoExamen> seguimientos =
        ref.watch(seguimientoEtsProvider);

    ref.listen<AsyncValue<List<Examen>>>(resultadosBusquedaProvider, (
      AsyncValue<List<Examen>>? anterior,
      AsyncValue<List<Examen>> actual,
    ) {
      final Object? error = actual.error;
      if (error is Failure && actual.hasValue) {
        mostrarErrorEnSnackbar(context, error);
      }
    });

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: <Widget>[
            const InsigniaEscom(altura: 30),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('Gestión de ETS'),
                Text(
                  'ESCOM · IPN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.6,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Acceso administrativo',
            icon: const Icon(Icons.admin_panel_settings_outlined),
            onPressed: () => Navigator.of(context).pushNamed('/admin'),
          ),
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
          padding: const EdgeInsets.only(bottom: 24),
          children: <Widget>[
            _bannerConvocatoria(context, convocatoria),
            FiltrosBusquedaBar(
              filtros: filtros,
              carreras: carrerasAsync.valueOrNull ?? const <Carrera>[],
              onCarreraCambiada: notificadorFiltros.seleccionarCarrera,
              onSemestreCambiado: notificadorFiltros.seleccionarSemestre,
              onUnidadCambiada: notificadorFiltros.escribirUnidadAprendizaje,
              onTurnoCambiado: notificadorFiltros.seleccionarTurno,
              onTipoPeriodoCambiado: notificadorFiltros.seleccionarTipoPeriodo,
              onLimpiar: notificadorFiltros.limpiar,
            ),
            const SizedBox(height: 4),
            _seccionResultados(
              context,
              ref,
              resultados,
              favoritos,
              seguimientos,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bannerConvocatoria(
    BuildContext context,
    ConvocatoriaEts convocatoria,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      decoration: BoxDecoration(
        gradient: AppTheme.gradienteEscom,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: widget.onIrAGuia,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.event_note_rounded,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        convocatoria.periodo,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Aplicación: ${convocatoria.fechasAplicacion} · '
                        '${CalculadoraEts.formatearPesos(convocatoria.costoPorExamen)} / ETS',
                        style: const TextStyle(
                          color: Color(0xE6FFFFFF),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onIrAGuia != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Guía',
                      style: TextStyle(
                        color: AppTheme.azulEscom,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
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
    Map<String, SeguimientoExamen> seguimientos,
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
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: <Widget>[
                  Text(
                    examenes.length == 1
                        ? '1 examen'
                        : '${examenes.length} exámenes',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const Spacer(),
                  _botonesAccion(context, examenes),
                ],
              ),
            ),
            if (_vistaTabla)
              TablaResultadosExamenes(
                examenes: examenes,
                favoritos: favoritos,
                onAlternarFavorito: (Examen examen) => ref
                    .read(favoritosExamenesProvider.notifier)
                    .alternar(examen.id),
                onAbrirDetalle: (Examen examen) => _abrirDetalle(context, examen),
              )
            else
              ListaResultadosExamenes(
                examenes: examenes,
                enCalendario: favoritos,
                seguimientos: seguimientos,
                onAbrirDetalle: (Examen examen) => _abrirDetalle(context, examen),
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

  Widget _botonesAccion(BuildContext context, List<Examen> examenes) {
    return Wrap(
      spacing: 6,
      children: <Widget>[
        IconButton.filledTonal(
          tooltip: _vistaTabla ? 'Ver como tarjetas' : 'Ver como tabla',
          icon: Icon(
            _vistaTabla
                ? Icons.view_agenda_outlined
                : Icons.table_chart_outlined,
          ),
          onPressed: () => setState(() => _vistaTabla = !_vistaTabla),
        ),
        IconButton.filledTonal(
          tooltip: 'Descargar en PDF',
          icon: const Icon(Icons.picture_as_pdf_outlined),
          onPressed: () => _exportarPdf(context, examenes),
        ),
        IconButton.filledTonal(
          tooltip: 'Compartir calendario (.ics)',
          icon: const Icon(Icons.event_available_outlined),
          onPressed: () => _exportarIcs(context, examenes),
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
