import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../../exams/presentation/screens/examen_detalle_screen.dart';
import '../../../exams/presentation/widgets/lista_resultados_examenes.dart';
import '../../../export/domain/calendario_telefono_service.dart';
import '../../../export/domain/ics_export_service.dart';
import '../../../export/domain/pdf_export_service.dart';
import '../../../favorites/presentation/providers/favoritos_provider.dart';
import '../providers/agenda_provider.dart';
import '../widgets/calendario_mensual.dart';

/// **Mis ETS**: concentra el calendario mensual y la lista cronológica de los
/// ETS que el usuario agregó desde el buscador, junto con el cálculo automático
/// del **pago compactado**, el registro opcional de su **boleta IPN** y el
/// avance individual de cada trámite.
class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({
    super.key,
    this.onIrABuscar,
    this.onIrAGuia,
  });

  final VoidCallback? onIrABuscar;
  final VoidCallback? onIrAGuia;

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  DateTime _mesEnfocado = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _diaSeleccionado = DateTime.now();
  bool _inicializado = false;
  bool _verTodos = false;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Examen>> examenesAsync =
        ref.watch(examenesEnCalendarioProvider);
    final RangoEts? rango = ref.watch(rangoEtsProvider).valueOrNull;
    final ConvocatoriaEts convocatoria = ref.watch(convocatoriaEtsProvider);
    final PerfilAlumnoEts perfil = ref.watch(perfilAlumnoProvider);
    final Map<String, SeguimientoExamen> seguimientos =
        ref.watch(seguimientoEtsProvider);

    // Al conocer el periodo oficial, centramos el calendario dentro de él una
    // sola vez (sin provocar reconstrucciones en cadena).
    if (!_inicializado && rango != null) {
      _inicializado = true;
      _mesEnfocado = rango.acotar(_mesEnfocado);
      final DateTime hoy = DateTime.now();
      _diaSeleccionado = rango.contieneDia(hoy)
          ? DateTime(hoy.year, hoy.month, hoy.day)
          : rango.primerMes;
    }

    final bool hayExamenes = examenesAsync.valueOrNull?.isNotEmpty ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis ETS'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Mi boleta y datos',
            icon: const Icon(Icons.badge_outlined),
            onPressed: () => _editarPerfilAlumno(context, perfil),
          ),
          IconButton(
            tooltip: 'Vaciar Mis ETS',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: hayExamenes ? _confirmarLimpiar : null,
          ),
          PopupMenuButton<_ExportarAgenda>(
            tooltip: 'Exportar mis ETS',
            icon: const Icon(Icons.ios_share_rounded),
            onSelected: _exportar,
            itemBuilder: (BuildContext context) =>
                const <PopupMenuEntry<_ExportarAgenda>>[
              PopupMenuItem<_ExportarAgenda>(
                value: _ExportarAgenda.pdf,
                child: ListTile(
                  leading: Icon(Icons.picture_as_pdf_outlined),
                  title: Text('Exportar mis ETS a PDF'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem<_ExportarAgenda>(
                value: _ExportarAgenda.ics,
                child: ListTile(
                  leading: Icon(Icons.calendar_today_outlined),
                  title: Text('Compartir mis ETS (.ics)'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: _cuerpo(examenesAsync, rango, convocatoria, perfil, seguimientos),
    );
  }

  Widget _cuerpo(
    AsyncValue<List<Examen>> examenesAsync,
    RangoEts? rango,
    ConvocatoriaEts convocatoria,
    PerfilAlumnoEts perfil,
    Map<String, SeguimientoExamen> seguimientos,
  ) {
    if (examenesAsync.isLoading && !examenesAsync.hasValue) {
      return const LoadingView(mensaje: 'Cargando tus ETS…');
    }
    if (examenesAsync.hasError && !examenesAsync.hasValue) {
      final Object? error = examenesAsync.error;
      return ErrorView(
        mensaje: error is Failure
            ? error.message
            : 'No fue posible cargar tu calendario',
        onReintentar: () => ref.invalidate(examenesEnCalendarioProvider),
      );
    }
    return _contenido(
      examenesAsync.valueOrNull ?? const <Examen>[],
      rango,
      convocatoria,
      perfil,
      seguimientos,
    );
  }

  Widget _contenido(
    List<Examen> examenes,
    RangoEts? rango,
    ConvocatoriaEts convocatoria,
    PerfilAlumnoEts perfil,
    Map<String, SeguimientoExamen> seguimientos,
  ) {
    final Map<DateTime, int> conteoPorDia = <DateTime, int>{};
    for (final Examen examen in examenes) {
      final DateTime dia = _normalizar(examen.fecha);
      conteoPorDia[dia] = (conteoPorDia[dia] ?? 0) + 1;
    }

    final List<Examen> delDia = examenes
        .where((Examen examen) => _mismoDia(examen.fecha, _diaSeleccionado))
        .toList();

    return CustomScrollView(
      slivers: <Widget>[
        if (examenes.isNotEmpty)
          SliverToBoxAdapter(
            child: _tarjetaResumenEts(
              context,
              examenes,
              convocatoria,
              perfil,
              seguimientos,
            ),
          ),
        if (!_verTodos)
          SliverToBoxAdapter(
            child: CalendarioMensual(
              mesEnfocado: _mesEnfocado,
              diaSeleccionado: _diaSeleccionado,
              conteoPorDia: conteoPorDia,
              mesMinimo: rango?.primerMes,
              mesMaximo: rango?.ultimoMes,
              onDiaSeleccionado: (DateTime dia) =>
                  setState(() => _diaSeleccionado = dia),
              onCambiarMes: (int delta) => setState(() {
                final DateTime nuevo =
                    DateTime(_mesEnfocado.year, _mesEnfocado.month + delta);
                _mesEnfocado = rango?.acotar(nuevo) ?? nuevo;
              }),
            ),
          ),
        if (examenes.isEmpty)
          SliverFillRemaining(hasScrollBody: false, child: _calendarioVacio())
        else if (_verTodos) ...<Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Text(
                'Todos tus ETS programados (${examenes.length})',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: ListaResultadosExamenes(
              examenes: examenes,
              enCalendario: examenes.map((Examen e) => e.id).toSet(),
              seguimientos: seguimientos,
              onAbrirDetalle: _abrirDetalle,
            ),
          ),
        ] else ...<Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                _capitalizar(DateFormatter.fechaLarga(_diaSeleccionado)),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
          if (delDia.isEmpty)
            SliverToBoxAdapter(child: _diaSinEts())
          else
            SliverToBoxAdapter(
              child: ListaResultadosExamenes(
                examenes: delDia,
                enCalendario: examenes.map((Examen e) => e.id).toSet(),
                seguimientos: seguimientos,
                onAbrirDetalle: _abrirDetalle,
              ),
            ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _tarjetaResumenEts(
    BuildContext context,
    List<Examen> examenes,
    ConvocatoriaEts convocatoria,
    PerfilAlumnoEts perfil,
    Map<String, SeguimientoExamen> seguimientos,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final double totalPago = CalculadoraEts.calcularPagoCompactado(
      examenes.length,
      convocatoria.costoPorExamen,
    );
    final int avanzados = examenes.where((Examen e) {
      final PasoTramiteEts paso =
          seguimientos[e.id]?.paso ?? PasoTramiteEts.pendiente;
      return paso.orden >= PasoTramiteEts.registradoSaes.orden;
    }).length;

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: esquema.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: AppTheme.azulEscom,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Pago compactado: ${CalculadoraEts.formatearPesos(totalPago)}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: esquema.primary,
                            ),
                      ),
                      Text(
                        '${examenes.length} ETS · $avanzados con registro SAES o superior',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: esquema.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                ActionChip(
                  avatar: const Icon(Icons.badge_outlined, size: 16),
                  label: Text(
                    perfil.boleta.isNotEmpty
                        ? 'Boleta: ${perfil.boleta}'
                        : 'Agregar boleta IPN',
                  ),
                  onPressed: () => _editarPerfilAlumno(context, perfil),
                ),
                ChoiceChip(
                  label: const Text('Por día'),
                  selected: !_verTodos,
                  onSelected: (_) => setState(() => _verTodos = false),
                ),
                ChoiceChip(
                  label: Text('Todos (${examenes.length})'),
                  selected: _verTodos,
                  onSelected: (_) => setState(() => _verTodos = true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _calendarioVacio() {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.event_note_outlined, size: 56, color: esquema.outline),
            const SizedBox(height: 14),
            Text(
              'Aún no agregas ETS',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Busca tus materias, abre cada examen y toca '
              '“Agregar a Mis ETS y recordarme” para calcular tu pago '
              'compactado y llevar tu calendario.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: esquema.onSurfaceVariant,
                  ),
            ),
            if (widget.onIrABuscar != null || widget.onIrAGuia != null) ...<Widget>[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  if (widget.onIrABuscar != null)
                    FilledButton.icon(
                      onPressed: widget.onIrABuscar,
                      icon: const Icon(Icons.search_rounded),
                      label: const Text('Buscar ETS'),
                    ),
                  if (widget.onIrAGuia != null)
                    OutlinedButton.icon(
                      onPressed: widget.onIrAGuia,
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('Ver Guía ETS'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _diaSinEts() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
      child: Center(
        child: Text(
          'No tienes ETS programados para este día.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }

  void _abrirDetalle(Examen examen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamenDetalleScreen(examenId: examen.id),
      ),
    );
  }

  Future<void> _editarPerfilAlumno(
    BuildContext context,
    PerfilAlumnoEts actual,
  ) async {
    final PerfilAlumnoEts? nuevo = await showDialog<PerfilAlumnoEts>(
      context: context,
      builder: (_) => _DialogoPerfilAlumno(actual: actual),
    );

    if (nuevo != null) {
      await ref.read(perfilAlumnoProvider.notifier).guardar(nuevo);
      if (context.mounted) {
        _avisar('Datos guardados localmente');
      }
    }
  }

  Future<void> _exportar(_ExportarAgenda formato) async {
    final List<Examen> examenes =
        ref.read(examenesEnCalendarioProvider).valueOrNull ?? const <Examen>[];
    if (examenes.isEmpty) {
      _avisar('Aún no agregas ETS a tu calendario');
      return;
    }
    final PerfilAlumnoEts perfil = ref.read(perfilAlumnoProvider);
    final ConvocatoriaEts convocatoria = ref.read(convocatoriaEtsProvider);
    final double total = CalculadoraEts.calcularPagoCompactado(
      examenes.length,
      convocatoria.costoPorExamen,
    );
    final List<String> detalles = <String>[
      if (perfil.nombre.isNotEmpty) 'Alumno: ${perfil.nombre}',
      if (perfil.boleta.isNotEmpty) 'Boleta: ${perfil.boleta}',
      'Pago compactado estimado: ${CalculadoraEts.formatearPesos(total)}',
    ];

    try {
      switch (formato) {
        case _ExportarAgenda.pdf:
          await PdfExportService.exportarYCompartir(
            examenes: examenes,
            titulo: 'Mi calendario de ETS — ${convocatoria.periodo}',
            subtituloExtra: detalles.join(' · '),
          );
        case _ExportarAgenda.ics:
          await IcsExportService.exportarComoArchivo(examenes);
      }
    } on Exception {
      _avisar('No fue posible exportar tu calendario');
    }
  }

  Future<void> _confirmarLimpiar() async {
    final int total =
        ref.read(examenesEnCalendarioProvider).valueOrNull?.length ?? 0;
    if (total == 0) {
      return;
    }
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_outlined),
        title: const Text('Vaciar Mis ETS'),
        content: Text(
          'Se quitarán los $total ETS que agregaste, también del calendario de tu '
          'teléfono. Esto no los borra de la oferta oficial.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Vaciar'),
          ),
        ],
      ),
    );
    if (confirmar ?? false) {
      await _limpiar();
    }
  }

  Future<void> _limpiar() async {
    try {
      try {
        await sl<CalendarioTelefonoService>().limpiarTodo();
      } on Exception {
        // Si falla el borrado en el teléfono, igual se vacía la app.
      }
      await ref.read(favoritosExamenesProvider.notifier).limpiar();
      await ref.read(seguimientoEtsProvider.notifier).limpiarTodo();
      _avisar('Tu calendario quedó vacío');
    } on Exception {
      _avisar('No fue posible limpiar tu calendario');
    }
  }

  void _avisar(String mensaje) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  String _capitalizar(String texto) =>
      texto.isEmpty ? texto : '${texto[0].toUpperCase()}${texto.substring(1)}';

  static DateTime _normalizar(DateTime fecha) =>
      DateTime(fecha.year, fecha.month, fecha.day);

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Formato de exportación del calendario.
enum _ExportarAgenda { pdf, ics }

class _DialogoPerfilAlumno extends StatefulWidget {
  const _DialogoPerfilAlumno({required this.actual});

  final PerfilAlumnoEts actual;

  @override
  State<_DialogoPerfilAlumno> createState() => _DialogoPerfilAlumnoState();
}

class _DialogoPerfilAlumnoState extends State<_DialogoPerfilAlumno> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _boletaCtrl;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController(text: widget.actual.nombre);
    _boletaCtrl = TextEditingController(text: widget.actual.boleta);
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _boletaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Datos del estudiante (IPN)'),
      content: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text(
              'Se guardan solo en tu teléfono para agilizar tu tira PDF y '
              'tener a la mano tu boleta para el comprobante bancario.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nombreCtrl,
              decoration: const InputDecoration(
                labelText: 'Nombre completo (opcional)',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _boletaCtrl,
              keyboardType: TextInputType.number,
              maxLength: 10,
              decoration: const InputDecoration(
                labelText: 'Número de boleta (10 dígitos)',
                hintText: 'Ej. 2023630123',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              validator: (String? valor) {
                if (!CalculadoraEts.esBoletaValida(valor ?? '')) {
                  return 'La boleta IPN debe tener 10 dígitos';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(
                widget.actual.copyWith(
                  nombre: _nombreCtrl.text.trim(),
                  boleta: _boletaCtrl.text.trim(),
                ),
              );
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
