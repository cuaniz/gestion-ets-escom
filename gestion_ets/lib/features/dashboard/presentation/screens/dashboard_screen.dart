import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../bitacora/presentation/bitacora_screen.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../ets_process/presentation/screens/elegibilidad_admin_screen.dart';
import '../../../ets_process/presentation/screens/guia_contenido_admin_screen.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../../exams/presentation/providers/examen_admin_provider.dart';
import '../../../moderacion/moderacion_screen.dart';
import '../../domain/estadisticas_dashboard.dart';
import '../providers/dashboard_provider.dart';
import '../widgets/barra_estadistica.dart';

/// **Panel de Control (Dashboard)**: estadísticas rápidas de la oferta de
/// exámenes y configuración de la convocatoria oficial de ETS (ESCOM · IPN).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<EstadisticasDashboard> estadisticas =
        ref.watch(estadisticasDashboardProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(examenesAdminProvider.future),
      child: estadisticas.when(
        loading: () => const LoadingView(mensaje: 'Calculando estadísticas…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure
              ? error.message
              : 'No fue posible calcular las estadísticas',
          onReintentar: () => ref.invalidate(examenesAdminProvider),
        ),
        data: (EstadisticasDashboard datos) => _Contenido(datos: datos),
      ),
    );
  }
}

class _Contenido extends ConsumerWidget {
  const _Contenido({required this.datos});

  final EstadisticasDashboard datos;

  int _maximoDe(List<ConteoPorEtiqueta> lista) {
    if (lista.isEmpty) {
      return 0;
    }
    return lista
        .map((ConteoPorEtiqueta c) => c.total)
        .reduce((int a, int b) => a > b ? a : b);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final ConvocatoriaEts convocatoria = ref.watch(convocatoriaEtsProvider);
    final int maximoCarrera = _maximoDe(datos.examenesPorCarrera);
    final int maximoTurno = _maximoDe(datos.examenesPorTurno);
    final int maximoTipo = _maximoDe(datos.examenesPorTipo);
    final int maximoDia = _maximoDe(datos.examenesPorDia);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _tarjetaConvocatoriaAdmin(context, convocatoria),
        const SizedBox(height: 16),
        // IntrinsicHeight + stretch: las dos tarjetas quedan del mismo alto.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _tarjetaResumen(
                  context,
                  icono: Icons.menu_book_rounded,
                  etiqueta: 'Materias en el calendario',
                  valor: '${datos.totalMaterias}',
                  detalle: datos.totalExamenes != datos.totalMaterias
                      ? '${datos.totalExamenes} horarios de examen'
                      : null,
                  color: esquema.primaryContainer,
                  colorTexto: esquema.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _tarjetaResumen(
                  context,
                  icono: Icons.upcoming_rounded,
                  etiqueta: 'Próximos exámenes',
                  valor: '${datos.proximosExamenes.length}',
                  detalle:
                      datos.proximosExamenes.isEmpty && datos.totalExamenes > 0
                          ? 'El periodo ya terminó'
                          : null,
                  color: esquema.tertiaryContainer,
                  colorTexto: esquema.onTertiaryContainer,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _tarjetaSeccion(
          context,
          titulo: 'Horarios de examen por carrera',
          contenido: datos.examenesPorCarrera.isEmpty
              ? const Text('Aún no hay exámenes registrados')
              : Column(
                  children: datos.examenesPorCarrera
                      .map((ConteoPorEtiqueta c) => BarraEstadistica(
                          conteo: c,
                          maximo: maximoCarrera,
                          color: esquema.primary))
                      .toList(),
                ),
        ),
        const SizedBox(height: 16),
        _tarjetaSeccion(
          context,
          titulo: 'Horarios de examen por turno',
          contenido: datos.examenesPorTurno.isEmpty
              ? const Text('Aún no hay exámenes registrados')
              : Column(
                  children: datos.examenesPorTurno
                      .map((ConteoPorEtiqueta c) => BarraEstadistica(
                          conteo: c,
                          maximo: maximoTurno,
                          color: esquema.tertiary))
                      .toList(),
                ),
        ),
        const SizedBox(height: 16),
        _tarjetaSeccion(
          context,
          titulo: 'Tipo de periodo ETS (IPN)',
          contenido: datos.examenesPorTipo.isEmpty
              ? const Text('Aún no hay exámenes registrados')
              : Column(
                  children: datos.examenesPorTipo
                      .map((ConteoPorEtiqueta c) => BarraEstadistica(
                          conteo: c,
                          maximo: maximoTipo,
                          color: AppTheme.azulEscomClaro))
                      .toList(),
                ),
        ),
        if (datos.examenesPorDia.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          _tarjetaSeccion(
            context,
            titulo: 'Exámenes por día de aplicación',
            contenido: Column(
              children: datos.examenesPorDia
                  .map((ConteoPorEtiqueta c) => BarraEstadistica(
                      conteo: c, maximo: maximoDia, color: esquema.secondary))
                  .toList(),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _tarjetaSeccion(
          context,
          titulo: 'Próximos exámenes',
          contenido: datos.proximosExamenes.isEmpty
              ? const Text('No hay exámenes próximos por aplicarse')
              : Column(
                  children: datos.proximosExamenes
                      .map((Examen examen) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: esquema.secondaryContainer,
                              child: Text(examen.fecha.day.toString()),
                            ),
                            title: Text(examen.unidadAprendizaje),
                            subtitle: Text(
                              '${DateFormatter.fechaCorta(examen.fecha)} · ${examen.turno.etiqueta} · ${examen.salonNombre}',
                            ),
                          ))
                      .toList(),
                ),
        ),
        const SizedBox(height: 16),
        // Estado del scraper: informativo, por eso va al final.
        const TarjetaUltimoScraper(),
      ],
    );
  }

  Widget _tarjetaConvocatoriaAdmin(
    BuildContext context,
    ConvocatoriaEts convocatoria,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: esquema.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.campaign_rounded, color: esquema.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Convocatoria ETS activa',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: esquema.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                      Text(
                        convocatoria.periodo,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _lineaDato(
                'Inscripción en ventanilla', convocatoria.fechasRegistroSaes),
            _lineaDato('Pago y validación', convocatoria.fechasPagoValidacion),
            _lineaDato('Aplicación de exámenes', convocatoria.fechasAplicacion),
            _lineaDato(
              'Costo por ETS',
              CalculadoraEts.formatearPesos(convocatoria.costoPorExamen),
            ),
            _lineaDato('Gestión Escolar', convocatoria.correoGestionEscolar),
            const SizedBox(height: 16),
            // Cuadrícula de 2 × 2 con botones del mismo tamaño.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _BotonAccion(
                      icono: Icons.edit_calendar_rounded,
                      texto: 'Editar convocatoria',
                      destacado: true,
                      onPressed: () =>
                          _abrirEditorConvocatoria(context, convocatoria),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BotonAccion(
                      icono: Icons.checklist_rounded,
                      texto: 'Pasos y documentos',
                      onPressed: () => _abrir(
                        context,
                        const GuiaContenidoAdminScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _BotonAccion(
                      icono: Icons.fact_check_rounded,
                      texto: 'Verificador de elegibilidad',
                      onPressed: () =>
                          _abrir(context, const ElegibilidadAdminScreen()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _BotonAccion(
                      icono: Icons.flag_outlined,
                      texto: 'Reportes de tips y grupos',
                      onPressed: () =>
                          _abrir(context, const ModeracionScreen()),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _abrir(BuildContext context, Widget pantalla) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => pantalla),
    );
  }

  Widget _lineaDato(String etiqueta, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 150,
            child: Text(
              etiqueta,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(valor, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirEditorConvocatoria(
    BuildContext context,
    ConvocatoriaEts convocatoria,
  ) {
    return showDialog<void>(
      context: context,
      builder: (_) => _DialogoEditarConvocatoria(convocatoria: convocatoria),
    );
  }

  Widget _tarjetaResumen(
    BuildContext context, {
    required IconData icono,
    required String etiqueta,
    required String valor,
    required Color color,
    required Color colorTexto,
    String? detalle,
  }) {
    final TextTheme textos = Theme.of(context).textTheme;
    return Card(
      color: color,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icono, color: colorTexto),
            const SizedBox(height: 8),
            Text(
              valor,
              style: textos.headlineMedium?.copyWith(
                color: colorTexto,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              etiqueta,
              style: textos.bodyMedium?.copyWith(color: colorTexto),
            ),
            if (detalle != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                detalle,
                style: textos.bodySmall?.copyWith(
                  color: colorTexto.withValues(alpha: 0.75),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tarjetaSeccion(BuildContext context,
      {required String titulo, required Widget contenido}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(titulo, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            contenido,
          ],
        ),
      ),
    );
  }
}

/// Botón de la cuadrícula de la convocatoria: ícono arriba y texto abajo
/// (hasta 2 renglones), todos del mismo alto.
class _BotonAccion extends StatelessWidget {
  const _BotonAccion({
    required this.icono,
    required this.texto,
    required this.onPressed,
    this.destacado = false,
  });

  final IconData icono;
  final String texto;
  final VoidCallback onPressed;

  /// El botón principal va relleno; los demás, solo con borde.
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    final Widget contenido = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(icono),
        const SizedBox(height: 6),
        Text(
          texto,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
    final ButtonStyle estilo = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll<Size>(Size.fromHeight(84)),
      padding: const WidgetStatePropertyAll<EdgeInsets>(
        EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
    return destacado
        ? FilledButton.tonal(
            onPressed: onPressed,
            style: estilo,
            child: contenido,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: estilo,
            child: contenido,
          );
  }
}

class _DialogoEditarConvocatoria extends ConsumerStatefulWidget {
  const _DialogoEditarConvocatoria({required this.convocatoria});

  final ConvocatoriaEts convocatoria;

  @override
  ConsumerState<_DialogoEditarConvocatoria> createState() =>
      _DialogoEditarConvocatoriaState();
}

class _DialogoEditarConvocatoriaState
    extends ConsumerState<_DialogoEditarConvocatoria> {
  final GlobalKey<FormState> _llave = GlobalKey<FormState>();
  late final TextEditingController _periodoCtrl;
  late final TextEditingController _registroCtrl;
  late final TextEditingController _pagoCtrl;
  late final TextEditingController _aplicacionCtrl;
  late final TextEditingController _costoCtrl;
  late final TextEditingController _cuentaCtrl;
  late final TextEditingController _indicacionesCtrl;
  late final TextEditingController _correoCtrl;

  @override
  void initState() {
    super.initState();
    final ConvocatoriaEts c = widget.convocatoria;
    _periodoCtrl = TextEditingController(text: c.periodo);
    _registroCtrl = TextEditingController(text: c.fechasRegistroSaes);
    _pagoCtrl = TextEditingController(text: c.fechasPagoValidacion);
    _aplicacionCtrl = TextEditingController(text: c.fechasAplicacion);
    _costoCtrl =
        TextEditingController(text: c.costoPorExamen.toStringAsFixed(2));
    _cuentaCtrl = TextEditingController(text: c.cuentaPagoInfo);
    _indicacionesCtrl = TextEditingController(text: c.indicacionesGenerales);
    _correoCtrl = TextEditingController(text: c.correoGestionEscolar);
  }

  @override
  void dispose() {
    _periodoCtrl.dispose();
    _registroCtrl.dispose();
    _pagoCtrl.dispose();
    _aplicacionCtrl.dispose();
    _costoCtrl.dispose();
    _cuentaCtrl.dispose();
    _indicacionesCtrl.dispose();
    _correoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Configurar convocatoria ETS'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _llave,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextFormField(
                  controller: _periodoCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Nombre del periodo'),
                  validator: _requerido,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _registroCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Fechas de inscripción en ventanilla'),
                  validator: _requerido,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _pagoCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Fechas pago y validación'),
                  validator: _requerido,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _aplicacionCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Fechas aplicación de exámenes'),
                  validator: _requerido,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _costoCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: 'Costo por ETS (MXN)'),
                  validator: (String? v) {
                    final double? numero =
                        double.tryParse((v ?? '').replaceAll(',', '.'));
                    if (numero == null || numero < 0) {
                      return 'Ingresa un monto válido';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _correoCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Correo de Gestión Escolar'),
                  validator: _requerido,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _cuentaCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'Instrucciones de pago compactado'),
                  validator: _requerido,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _indicacionesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: 'Indicaciones generales'),
                  validator: _requerido,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => _publicar(
            () => ref
                .read(guiaTramiteProvider.notifier)
                .restablecerConvocatoria(),
          ),
          child: const Text('Restablecer'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }

  String? _requerido(String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return 'Campo obligatorio';
    }
    return null;
  }

  Future<void> _guardar() async {
    if (!(_llave.currentState?.validate() ?? false)) {
      return;
    }
    final double costo =
        double.parse(_costoCtrl.text.trim().replaceAll(',', '.'));
    final ConvocatoriaEts actualizada = ConvocatoriaEts(
      periodo: _periodoCtrl.text.trim(),
      fechasRegistroSaes: _registroCtrl.text.trim(),
      fechasPagoValidacion: _pagoCtrl.text.trim(),
      fechasAplicacion: _aplicacionCtrl.text.trim(),
      costoPorExamen: costo,
      cuentaPagoInfo: _cuentaCtrl.text.trim(),
      indicacionesGenerales: _indicacionesCtrl.text.trim(),
      correoGestionEscolar: _correoCtrl.text.trim(),
    );
    await _publicar(
      () => ref
          .read(guiaTramiteProvider.notifier)
          .actualizarConvocatoria(actualizada),
    );
  }

  /// Publica en la nube; si falla (sin internet o sin permiso) lo avisa y
  /// deja el diálogo abierto.
  Future<void> _publicar(Future<void> Function() accion) async {
    try {
      await accion();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Convocatoria publicada para todos los alumnos')),
        );
      }
    } on Failure catch (falla) {
      if (mounted) {
        mostrarErrorEnSnackbar(context, falla);
      }
    }
  }
}
