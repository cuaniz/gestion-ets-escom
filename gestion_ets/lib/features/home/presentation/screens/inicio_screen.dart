import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../routing/app_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/marca_ipn.dart';
import '../../../agenda/domain/resumen_mis_ets.dart';
import '../../../agenda/presentation/providers/agenda_provider.dart';
import '../../../auth/domain/entities/usuario.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../ets_process/presentation/widgets/tarjeta_convocatoria.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../../exams/presentation/screens/examen_detalle_screen.dart';
import '../../../exams/presentation/widgets/lista_resultados_examenes.dart';
import '../../../exams/presentation/widgets/material_profesor.dart';
import '../../../export/domain/calendario_telefono_service.dart';
import '../../../export/domain/ics_export_service.dart';
import '../../../export/domain/pdf_export_service.dart';
import '../../../favorites/presentation/providers/favoritos_provider.dart';

/// **Inicio**: la situación del alumno de un vistazo, en lugar de soltarlo
/// directo en el buscador.
///
/// - Convocatoria vigente (registro, pago y aplicación).
/// - Sin ETS: los tres pasos para empezar, con acceso al buscador y a la guía.
/// - Con ETS: el **próximo examen** con cuenta regresiva, avisos (traslapes o
///   ETS sin registrar en SAES), resumen de pago y avance del trámite, y la
///   **agenda por día** de Mis ETS.
class InicioScreen extends ConsumerWidget {
  const InicioScreen({super.key, this.onIrABuscar, this.onIrAGuia});

  final VoidCallback? onIrABuscar;
  final VoidCallback? onIrAGuia;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Examen>> examenesAsync =
        ref.watch(ref.watch(agendaCuentaActivaProvider));
    final ConvocatoriaEts convocatoria = ref.watch(convocatoriaEtsProvider);
    final Map<String, SeguimientoExamen> seguimientos =
        ref.watch(seguimientoEtsProvider);
    final Usuario? usuario = ref.watch(sesionAuthProvider).valueOrNull;

    final List<Examen> examenes = examenesAsync.valueOrNull ?? const <Examen>[];
    final ResumenMisEts resumen = ResumenMisEts.calcular(
      examenes: examenes,
      seguimientos: seguimientos,
      costoPorExamen: convocatoria.costoPorExamen,
      ahora: DateTime.now(),
    );
    final String nombre = usuario?.nombreCompleto ?? '';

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
          if (!resumen.estaVacio)
            PopupMenuButton<_AccionMisEts>(
              tooltip: 'Opciones de Mis ETS',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (_AccionMisEts accion) =>
                  _alElegirAccion(context, ref, accion, resumen),
              itemBuilder: (BuildContext _) => const <PopupMenuEntry<_AccionMisEts>>[
                PopupMenuItem<_AccionMisEts>(
                  value: _AccionMisEts.pdf,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.picture_as_pdf_outlined),
                    title: Text('Exportar mis ETS a PDF'),
                  ),
                ),
                PopupMenuItem<_AccionMisEts>(
                  value: _AccionMisEts.ics,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.calendar_today_outlined),
                    title: Text('Compartir mis ETS (.ics)'),
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem<_AccionMisEts>(
                  value: _AccionMisEts.vaciar,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_sweep_outlined),
                    title: Text('Vaciar Mis ETS'),
                  ),
                ),
              ],
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.invalidate(ref.read(agendaCuentaActivaProvider)),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: <Widget>[
            _saludo(context, nombre, resumen),
            TarjetaConvocatoria(convocatoria: convocatoria, onIrAGuia: onIrAGuia),
            const SizedBox(height: 8),
            if (usuario == null)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(RutasApp.login),
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('Iniciar sesión para usar Mis ETS'),
                ),
              )
            else if (examenesAsync.isLoading && !examenesAsync.hasValue)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: LoadingView(mensaje: 'Cargando tus ETS…'),
              )
            else if (examenesAsync.hasError && !examenesAsync.hasValue)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: ErrorView(
                  mensaje: examenesAsync.error is Failure
                      ? (examenesAsync.error! as Failure).message
                      : 'No fue posible cargar tus ETS',
                  onReintentar: () =>
                      ref.invalidate(ref.read(agendaCuentaActivaProvider)),
                ),
              )
            else if (resumen.estaVacio)
              _primerosPasos(context)
            else ...<Widget>[
              _tarjetaProximo(context, resumen),
              ..._avisos(context, resumen, convocatoria),
              _datosClave(context, resumen),
              _agenda(context, resumen, seguimientos),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Secciones
  // ---------------------------------------------------------------------------

  Widget _saludo(BuildContext context, String nombre, ResumenMisEts resumen) {
    final TextTheme texto = Theme.of(context).textTheme;
    final String primerNombre = nombre.trim().split(RegExp(r'\s+')).first;
    final String subtitulo;
    if (resumen.estaVacio) {
      subtitulo = 'Arma tu calendario de ETS en tres pasos.';
    } else if (resumen.todosPresentados) {
      subtitulo = 'Ya presentaste todos tus ETS de este periodo.';
    } else {
      subtitulo = 'Tienes ${resumen.examenes.length} ETS en tu calendario.';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            primerNombre.isEmpty ? 'Hola' : 'Hola, $primerNombre',
            style: texto.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            subtitulo,
            style: texto.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _primerosPasos(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;

    Widget paso(int numero, String titulo, String detalle) {
      return ListTile(
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: esquema.primaryContainer,
          child: Text(
            '$numero',
            style: TextStyle(
              color: esquema.onPrimaryContainer,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(detalle),
      );
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            paso(1, 'Busca tu materia',
                'Por nombre, carrera o semestre, y elige el horario que te acomode.'),
            paso(2, 'Agrégala a Mis ETS',
                'Te recordamos antes del examen y la ponemos en el calendario del teléfono.'),
            paso(3, 'Sigue tu trámite',
                'Pago, registro en SAES y comprobante: aquí verás qué te falta.'),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  if (onIrABuscar != null)
                    FilledButton.icon(
                      onPressed: onIrABuscar,
                      icon: const Icon(Icons.search_rounded),
                      label: const Text('Buscar mis materias'),
                    ),
                  if (onIrAGuia != null)
                    OutlinedButton.icon(
                      onPressed: onIrAGuia,
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('¿Cómo inscribirme?'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaProximo(BuildContext context, ResumenMisEts resumen) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    final Examen? proximo = resumen.proximo;

    if (proximo == null) {
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          leading: Icon(Icons.task_alt_rounded, color: esquema.primary, size: 32),
          title: const Text(
            'Terminaste tus ETS',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: const Text(
            'Abre cada examen de tu agenda para registrar tu calificación.',
          ),
        ),
      );
    }

    final DateTime fin = proximo.fecha
        .add(const Duration(hours: AppConstants.duracionExamenHoras));

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      color: esquema.primaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _abrirDetalle(context, proximo),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    'Tu próximo ETS',
                    style: texto.labelLarge?.copyWith(
                      color: esquema.onPrimaryContainer,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: esquema.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      resumen.textoCuentaRegresiva ?? '',
                      style: TextStyle(
                        color: esquema.onPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                proximo.unidadAprendizaje,
                style: texto.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: esquema.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 6),
              _fila(
                context,
                Icons.event_rounded,
                '${_capitalizar(DateFormatter.fechaLarga(proximo.fecha))} · '
                '${DateFormatter.hora(proximo.fecha)}–${DateFormatter.hora(fin)} h',
              ),
              const SizedBox(height: 2),
              _fila(context, Icons.meeting_room_outlined, proximo.salonNombre),
              const SizedBox(height: 10),
              ResumenMaterialProfesor(examen: proximo),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fila(BuildContext context, IconData icono, String texto) {
    final Color color = Theme.of(context).colorScheme.onPrimaryContainer;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icono, size: 16, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(texto, style: TextStyle(color: color)),
        ),
      ],
    );
  }

  List<Widget> _avisos(
    BuildContext context,
    ResumenMisEts resumen,
    ConvocatoriaEts convocatoria,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final List<Widget> avisos = <Widget>[];

    for (final TraslapeEts t in resumen.traslapes) {
      avisos.add(
        _aviso(
          context,
          icono: Icons.warning_amber_rounded,
          fondo: esquema.errorContainer,
          color: esquema.onErrorContainer,
          titulo: 'Horarios empalmados',
          detalle: '«${t.a.unidadAprendizaje}» y «${t.b.unidadAprendizaje}» '
              'se cruzan. Cambia uno de los dos horarios.',
          onTap: () => _abrirDetalle(context, t.b),
        ),
      );
    }

    // Antes de que pasen los exámenes, recordar los que faltan en SAES.
    final List<Examen> pendientes = resumen.sinRegistrar
        .where((Examen e) => e.fecha.isAfter(DateTime.now()))
        .toList();
    if (pendientes.isNotEmpty) {
      final int n = pendientes.length;
      avisos.add(
        _aviso(
          context,
          icono: Icons.how_to_reg_outlined,
          fondo: esquema.secondaryContainer,
          color: esquema.onSecondaryContainer,
          titulo: n == 1
              ? '1 ETS sin registrar en SAES'
              : '$n ETS sin registrar en SAES',
          detalle: 'Registro: ${convocatoria.fechasRegistroSaes}. '
              'Marca tu avance dentro de cada examen.',
          onTap: () => _abrirDetalle(context, pendientes.first),
        ),
      );
    }
    return avisos;
  }

  Widget _aviso(
    BuildContext context, {
    required IconData icono,
    required Color fondo,
    required Color color,
    required String titulo,
    required String detalle,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      color: fondo,
      child: ListTile(
        leading: Icon(icono, color: color),
        title: Text(
          titulo,
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(detalle, style: TextStyle(color: color)),
        trailing: Icon(Icons.chevron_right_rounded, color: color),
        onTap: onTap,
      ),
    );
  }

  Widget _datosClave(BuildContext context, ResumenMisEts resumen) {
    final int total = resumen.examenes.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: <Widget>[
          _Dato(
            icono: Icons.event_note_outlined,
            valor: '$total',
            etiqueta: 'ETS',
          ),
          const SizedBox(width: 8),
          _Dato(
            icono: Icons.payments_outlined,
            valor: CalculadoraEts.formatearPesos(resumen.totalPago),
            etiqueta: 'Pago compactado',
          ),
          const SizedBox(width: 8),
          _Dato(
            icono: Icons.how_to_reg_outlined,
            valor: '${resumen.registradosEnSaes}/$total',
            etiqueta: 'En SAES',
            progreso: total == 0 ? 0 : resumen.registradosEnSaes / total,
          ),
        ],
      ),
    );
  }

  Widget _agenda(
    BuildContext context,
    ResumenMisEts resumen,
    Map<String, SeguimientoExamen> seguimientos,
  ) {
    final TextTheme texto = Theme.of(context).textTheme;
    final Set<String> ids = resumen.examenes.map((Examen e) => e.id).toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 8, 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Mi agenda',
                  style: texto.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (onIrABuscar != null)
                TextButton.icon(
                  onPressed: onIrABuscar,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Agregar materia'),
                ),
            ],
          ),
        ),
        for (final DiaDeEts dia in resumen.porDia) ...<Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Text(
              _capitalizar(DateFormatter.fechaLarga(dia.dia)),
              style: texto.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ListaResultadosExamenes(
            examenes: dia.examenes,
            enCalendario: ids,
            seguimientos: seguimientos,
            onAbrirDetalle: (Examen e) => _abrirDetalle(context, e),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Acciones
  // ---------------------------------------------------------------------------

  void _abrirDetalle(BuildContext context, Examen examen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamenDetalleScreen(examenId: examen.id),
      ),
    );
  }

  Future<void> _alElegirAccion(
    BuildContext context,
    WidgetRef ref,
    _AccionMisEts accion,
    ResumenMisEts resumen,
  ) async {
    switch (accion) {
      case _AccionMisEts.pdf:
      case _AccionMisEts.ics:
        await _exportar(context, ref, accion, resumen);
      case _AccionMisEts.vaciar:
        await _confirmarVaciar(context, ref, resumen.examenes.length);
    }
  }

  Future<void> _exportar(
    BuildContext context,
    WidgetRef ref,
    _AccionMisEts formato,
    ResumenMisEts resumen,
  ) async {
    final Usuario? perfil = ref.read(sesionAuthProvider).valueOrNull;
    if (perfil == null) return;
    final ConvocatoriaEts convocatoria = ref.read(convocatoriaEtsProvider);
    final List<String> detalles = <String>[
      if (perfil.nombreCompleto.isNotEmpty) 'Alumno: ${perfil.nombreCompleto}',
      if (perfil.boleta.isNotEmpty) 'Boleta: ${perfil.boleta}',
      'Pago compactado estimado: ${CalculadoraEts.formatearPesos(resumen.totalPago)}',
    ];
    try {
      if (formato == _AccionMisEts.pdf) {
        await PdfExportService.exportarYCompartir(
          examenes: resumen.examenes,
          titulo: 'Mi calendario de ETS — ${convocatoria.periodo}',
          subtituloExtra: detalles.join(' · '),
        );
      } else {
        await IcsExportService.exportarComoArchivo(resumen.examenes);
      }
    } on Exception {
      if (context.mounted) {
        _avisar(context, 'No fue posible exportar tu calendario');
      }
    }
  }

  Future<void> _confirmarVaciar(
    BuildContext context,
    WidgetRef ref,
    int total,
  ) async {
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
    if (confirmar != true || !context.mounted) {
      return;
    }
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    final FavoritosExamenes favoritos =
        ref.read(favoritosExamenesProvider(cuentaId).notifier);
    final SeguimientoEtsNotifier seguimiento =
        ref.read(seguimientoEtsProvider.notifier);
    try {
      try {
        await sl<CalendarioTelefonoService>().limpiarTodo(cuentaId);
      } on Exception {
        // Si falla el borrado en el teléfono, igual se vacía la app.
      }
      if (!context.mounted || ref.read(idCuentaActivaProvider) != cuentaId) {
        return;
      }
      await seguimiento.limpiarTodo();
      await favoritos.limpiar();
      if (context.mounted) {
        _avisar(context, 'Tu calendario quedó vacío');
      }
    } on Exception {
      if (context.mounted) {
        _avisar(context, 'No fue posible limpiar tu calendario');
      }
    }
  }

  void _avisar(BuildContext context, String mensaje) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  static String _capitalizar(String texto) =>
      texto.isEmpty ? texto : '${texto[0].toUpperCase()}${texto.substring(1)}';
}

enum _AccionMisEts { pdf, ics, vaciar }

/// Dato clave del resumen (cantidad, pago, avance) en una tarjeta pequeña.
class _Dato extends StatelessWidget {
  const _Dato({
    required this.icono,
    required this.valor,
    required this.etiqueta,
    this.progreso,
  });

  final IconData icono;
  final String valor;
  final String etiqueta;
  final double? progreso;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icono, size: 18, color: esquema.primary),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  valor,
                  style: texto.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                etiqueta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: texto.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
              ),
              if (progreso != null) ...<Widget>[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: progreso, minHeight: 4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
