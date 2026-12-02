import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../routing/app_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/media/media_picker_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/launcher_helper.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../agenda/presentation/providers/agenda_provider.dart';
import '../../../catalogs/domain/entities/salon.dart';
import '../../../catalogs/presentation/providers/catalogo_provider.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../export/domain/calendario_telefono_service.dart';
import '../../../favorites/presentation/providers/favoritos_provider.dart';
import '../../../notifications/presentation/providers/notificacion_provider.dart';
import '../../domain/entities/examen.dart';
import '../providers/examen_search_provider.dart';
import '../widgets/material_profesor.dart';

/// Detalle de un examen: información completa de ESCOM-IPN (academia, tipo de
/// ETS, indicaciones, salón, horario) y acciones. **Agregar a mis ETS y
/// recordarme** lo guarda en *Mis ETS*, lo escribe en el **calendario del
/// teléfono** y programa la **notificación local** con la anticipación elegida;
/// si hay traslape o ya está esa materia, ofrece *cambiar* en vez de duplicar.
/// Incluye **ubicación en mapa**, **seguimiento del trámite SAES/pago** y
/// **contacto con Gestión Escolar**.
class ExamenDetalleScreen extends ConsumerWidget {
  const ExamenDetalleScreen({super.key, required this.examenId});

  final String examenId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Examen> examenAsync =
        ref.watch(examenPorIdProvider(examenId));

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del ETS')),
      body: examenAsync.when(
        loading: () => const LoadingView(mensaje: 'Cargando examen…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure
              ? error.message
              : 'No fue posible cargar el examen',
          onReintentar: () => ref.invalidate(examenPorIdProvider(examenId)),
        ),
        data: (Examen examen) => _Contenido(examen: examen),
      ),
    );
  }
}

class _Contenido extends ConsumerWidget {
  const _Contenido({required this.examen});

  final Examen examen;

  static const Duration _duracionExamen =
      Duration(hours: AppConstants.duracionExamenHoras);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final AsyncValue<Set<String>> enCalendario =
        ref.watch(ref.watch(favoritosCuentaActivaProvider));
    final bool tieneSesion = ref.watch(idCuentaActivaProvider) != null;
    final bool esEnCalendario =
        enCalendario.valueOrNull?.contains(examen.id) ?? false;
    final int anticipacionHoras = ref.watch(anticipacionRecordatorioProvider);
    final bool notificacionesActivas = ref.watch(notificacionesActivasProvider);
    final ConvocatoriaEts convocatoria = ref.watch(convocatoriaEtsProvider);
    final Map<String, SeguimientoExamen> seguimientos =
        ref.watch(seguimientoEtsProvider);
    final SeguimientoExamen seguimiento =
        seguimientos[examen.id] ?? SeguimientoExamen(examenId: examen.id);
    final List<Salon> salones =
        ref.watch(salonesCatalogoProvider).valueOrNull ?? const <Salon>[];

    String? urlMapaSalon;
    for (final Salon s in salones) {
      if (s.id == examen.salonId) {
        urlMapaSalon = s.direccionMapa;
        break;
      }
    }

    final DateTime finExamen = examen.fecha.add(_duracionExamen);
    final String horarioCompleto =
        '${DateFormatter.hora(examen.fecha)} – ${DateFormatter.hora(finExamen)} h '
        '· ${examen.turno.etiqueta}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    Chip(
                      label: Text('ETS ${examen.tipoPeriodo.etiqueta}'),
                      visualDensity: VisualDensity.compact,
                    ),
                    if (esEnCalendario)
                      Chip(
                        avatar: Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: esquema.primary,
                        ),
                        label: Text(seguimiento.paso.etiqueta),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  examen.unidadAprendizaje,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${examen.carreraNombre} · ${examen.semestre}.º semestre',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: esquema.onSurfaceVariant,
                      ),
                ),
                const Divider(height: 28),
                _filaInfo(
                  context,
                  Icons.event_rounded,
                  'Fecha',
                  DateFormatter.fechaLarga(examen.fecha),
                ),
                _filaInfo(
                  context,
                  Icons.schedule_rounded,
                  'Horario (duración 2 h)',
                  horarioCompleto,
                ),
                _filaInfo(
                  context,
                  Icons.meeting_room_rounded,
                  'Salón / Laboratorio',
                  examen.salonNombre,
                ),
                _filaInfo(
                  context,
                  Icons.person_rounded,
                  'Profesor evaluador',
                  examen.profesorEvaluador,
                ),
                if (examen.academia.isNotEmpty)
                  _filaInfo(
                    context,
                    Icons.account_balance_rounded,
                    'Academia',
                    examen.academia,
                  ),
                if (examen.indicaciones.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: esquema.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: esquema.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            examen.indicaciones,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SeccionMaterialProfesor(examen: examen),
        const SizedBox(height: 16),
        _seccionAcciones(
          context,
          ref,
          tieneSesion,
          esEnCalendario,
          anticipacionHoras,
          notificacionesActivas,
          urlMapaSalon,
          convocatoria,
        ),
        if (esEnCalendario) ...<Widget>[
          const SizedBox(height: 16),
          _tarjetaSeguimiento(context, ref, seguimiento),
        ],
      ],
    );
  }

  Widget _filaInfo(
    BuildContext context,
    IconData icono,
    String etiqueta,
    String valor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icono, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(etiqueta, style: Theme.of(context).textTheme.labelMedium),
                Text(valor, style: Theme.of(context).textTheme.bodyLarge),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _seccionAcciones(
    BuildContext context,
    WidgetRef ref,
    bool tieneSesion,
    bool esEnCalendario,
    int anticipacionHoras,
    bool notificacionesActivas,
    String? urlMapaSalon,
    ConvocatoriaEts convocatoria,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Recordatorio y acciones',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            if (tieneSesion) ...<Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    'Avisar antes:',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: esquema.onSurfaceVariant,
                        ),
                  ),
                  for (final int h in AppConstants.opcionesAnticipacionHoras)
                    ChoiceChip(
                      label: Text('$h h'),
                      selected: anticipacionHoras == h,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) async {
                        final String? cuentaId =
                            ref.read(idCuentaActivaProvider);
                        if (cuentaId == null) return;
                        await ref
                            .read(anticipacionRecordatorioProvider.notifier)
                            .seleccionarHoras(h);
                        if (esEnCalendario &&
                            notificacionesActivas &&
                            context.mounted &&
                            ref.read(idCuentaActivaProvider) == cuentaId) {
                          await ref
                              .read(recordatorioExamenProvider.notifier)
                              .activar(examen, cuentaId,
                                  anticipacion: Duration(hours: h));
                          if (context.mounted) {
                            _mostrarAviso(
                              context,
                              'Recordatorio actualizado a $h h antes del ETS.',
                            );
                          }
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            if (!tieneSesion)
              FilledButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushNamed(RutasApp.login),
                icon: const Icon(Icons.login_rounded),
                label: const Text('Iniciar sesión para agregar a Mis ETS'),
              )
            else if (esEnCalendario)
              OutlinedButton.icon(
                onPressed: () => _quitarDelCalendario(context, ref),
                icon: const Icon(Icons.event_busy_outlined),
                label: const Text('Quitar de Mis ETS'),
              )
            else
              FilledButton.icon(
                onPressed: () => _agregarAlCalendario(
                  context,
                  ref,
                  anticipacionHoras,
                  notificacionesActivas,
                ),
                icon: const Icon(Icons.event_available_outlined),
                label: const Text('Agregar a Mis ETS y recordarme'),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => _abrirMapa(context, urlMapaSalon),
                  icon: const Icon(Icons.location_on_outlined),
                  label: const Text('Cómo llegar'),
                ),
                OutlinedButton.icon(
                  onPressed: _compartirDetalle,
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Compartir'),
                ),
                TextButton.icon(
                  onPressed: () => _contactarSoporte(context, convocatoria),
                  icon: const Icon(Icons.support_agent_outlined),
                  label: const Text('Gestión Escolar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaSeguimiento(
    BuildContext context,
    WidgetRef ref,
    SeguimientoExamen seguimiento,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final SeguimientoEtsNotifier notificador =
        ref.read(seguimientoEtsProvider.notifier);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.fact_check_outlined, color: esquema.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Seguimiento de tu trámite',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      _editarDatosSeguimiento(context, ref, seguimiento),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Folio / Nota'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                for (final PasoTramiteEts paso in PasoTramiteEts.values)
                  ChoiceChip(
                    label: Text(paso.etiqueta),
                    selected: seguimiento.paso == paso,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) =>
                        notificador.guardar(seguimiento.copyWith(paso: paso)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Comprobante SAES impreso (2 tantos)'),
              subtitle: const Text(
                'Necesario para validación en Gestión Escolar y acceso al examen',
              ),
              value: seguimiento.comprobanteImpreso,
              onChanged: (bool valor) => notificador.guardar(
                seguimiento.copyWith(comprobanteImpreso: valor),
              ),
            ),
            if (seguimiento.folioSaes.isNotEmpty ||
                seguimiento.calificacion != null ||
                seguimiento.notas.isNotEmpty) ...<Widget>[
              const Divider(height: 16),
              if (seguimiento.folioSaes.isNotEmpty)
                Text(
                  'Folio / Referencia: ${seguimiento.folioSaes}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (seguimiento.calificacion != null)
                Text(
                  'Resultado: ${CalculadoraEts.evaluarCalificacion(seguimiento.calificacion)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: CalculadoraEts.estaAprobado(
                          seguimiento.calificacion,
                        )
                            ? esquema.primary
                            : esquema.error,
                      ),
                ),
              if (seguimiento.notas.isNotEmpty)
                Text(
                  'Notas: ${seguimiento.notas}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: esquema.onSurfaceVariant,
                      ),
                ),
            ],
            const Divider(height: 20),
            _seccionFotoComprobante(context, ref, seguimiento),
          ],
        ),
      ),
    );
  }

  Widget _seccionFotoComprobante(
    BuildContext context,
    WidgetRef ref,
    SeguimientoExamen seguimiento,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final bool tieneFoto = seguimiento.comprobanteFotoPath.isNotEmpty &&
        File(seguimiento.comprobanteFotoPath).existsSync();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.receipt_long_outlined, size: 18, color: esquema.primary),
            const SizedBox(width: 8),
            Text(
              'Evidencia de pago / comprobante SAES',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (tieneFoto) ...<Widget>[
          GestureDetector(
            onTap: () => _verComprobanteCompleto(
              context,
              seguimiento.comprobanteFotoPath,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(seguimiento.comprobanteFotoPath),
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ] else
          Text(
            'Toma una foto de tu voucher bancario o comprobante SAES para '
            'tenerlo a la mano el día del examen.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: esquema.onSurfaceVariant,
                ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            OutlinedButton.icon(
              onPressed: () => _adjuntarFotoComprobante(
                context,
                ref,
                seguimiento,
                OrigenImagen.camara,
              ),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: Text(tieneFoto ? 'Tomar otra' : 'Cámara'),
            ),
            OutlinedButton.icon(
              onPressed: () => _adjuntarFotoComprobante(
                context,
                ref,
                seguimiento,
                OrigenImagen.galeria,
              ),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Galería'),
            ),
            if (tieneFoto)
              TextButton.icon(
                onPressed: () => _quitarFotoComprobante(context, ref, seguimiento),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: esquema.error,
                ),
                label: Text(
                  'Quitar',
                  style: TextStyle(color: esquema.error),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _adjuntarFotoComprobante(
    BuildContext context,
    WidgetRef ref,
    SeguimientoExamen seguimiento,
    OrigenImagen origen,
  ) async {
    try {
      final String? ruta = await sl<MediaPickerService>().seleccionarImagen(
        origen,
        subcarpeta: 'comprobantes',
      );
      if (ruta == null || !context.mounted) {
        return;
      }
      final String anterior = seguimiento.comprobanteFotoPath;
      await ref.read(seguimientoEtsProvider.notifier).guardar(
            seguimiento.copyWith(comprobanteFotoPath: ruta),
          );
      if (anterior.isNotEmpty && anterior != ruta) {
        await sl<MediaPickerService>().eliminarArchivoLocal(anterior);
      }
      if (context.mounted) {
        _mostrarAviso(context, 'Comprobante guardado en el seguimiento del ETS');
      }
    } on Failure catch (f) {
      if (context.mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }

  Future<void> _quitarFotoComprobante(
    BuildContext context,
    WidgetRef ref,
    SeguimientoExamen seguimiento,
  ) async {
    final String anterior = seguimiento.comprobanteFotoPath;
    await ref.read(seguimientoEtsProvider.notifier).guardar(
          seguimiento.copyWith(comprobanteFotoPath: ''),
        );
    await sl<MediaPickerService>().eliminarArchivoLocal(anterior);
    if (context.mounted) {
      _mostrarAviso(context, 'Foto del comprobante eliminada');
    }
  }

  Future<void> _verComprobanteCompleto(BuildContext context, String ruta) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: <Widget>[
            InteractiveViewer(
              child: Image.file(File(ruta), fit: BoxFit.contain),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: IconButton.filledTonal(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editarDatosSeguimiento(
    BuildContext context,
    WidgetRef ref,
    SeguimientoExamen actual,
  ) async {
    final SeguimientoExamen? actualizado = await showDialog<SeguimientoExamen>(
      context: context,
      builder: (_) => _DialogoControlSeguimiento(actual: actual),
    );
    if (actualizado != null) {
      await ref.read(seguimientoEtsProvider.notifier).guardar(actualizado);
    }
  }

  Future<void> _abrirMapa(BuildContext context, String? urlMapa) async {
    try {
      await LauncherHelper.abrirMapa(urlMapa);
    } on Failure catch (f) {
      if (context.mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }

  Future<void> _compartirDetalle() async {
    final DateTime fin = examen.fecha.add(_duracionExamen);
    final String texto = 'ETS ESCOM · IPN\n'
        'Materia: ${examen.unidadAprendizaje}\n'
        'Carrera: ${examen.carreraNombre} (${examen.semestre}.º sem)\n'
        'Fecha: ${DateFormatter.fechaLarga(examen.fecha)}\n'
        'Horario: ${DateFormatter.hora(examen.fecha)} – ${DateFormatter.hora(fin)} h (${examen.turno.etiqueta})\n'
        'Salón: ${examen.salonNombre}\n'
        'Profesor evaluador: ${examen.profesorEvaluador}';
    await Share.share(texto, subject: 'ETS · ${examen.unidadAprendizaje}');
  }

  Future<void> _contactarSoporte(
    BuildContext context,
    ConvocatoriaEts convocatoria,
  ) async {
    try {
      await LauncherHelper.enviarCorreoSoporte(
        correoDestino: convocatoria.correoGestionEscolar,
        asunto: 'Duda sobre mi ETS de ${examen.unidadAprendizaje}',
      );
    } on Failure catch (f) {
      if (context.mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }

  /// Agrega el examen a **Mis ETS** (app) + **calendario del teléfono** y
  /// programa el **recordatorio**. Si el ETS **se traslapa** con otro o si **ya
  /// está esa misma materia** en otro horario, ofrece *cambiar* (reemplazar el
  /// que estorba por este) en vez de duplicar.
  Future<void> _agregarAlCalendario(
    BuildContext context,
    WidgetRef ref,
    int anticipacionHoras,
    bool notificacionesActivas,
  ) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    final List<Examen> agregados =
        await ref.read(ref.read(agendaCuentaActivaProvider).future);

    final DateTime inicio = examen.fecha;
    final DateTime fin = examen.fecha.add(_duracionExamen);
    final List<Examen> traslapes = <Examen>[];
    final List<Examen> mismaMateria = <Examen>[];
    for (final Examen otro in agregados) {
      if (otro.id == examen.id) {
        continue;
      }
      final bool seTraslapan =
          inicio.isBefore(otro.fecha.add(_duracionExamen)) &&
              otro.fecha.isBefore(fin);
      if (seTraslapan) {
        traslapes.add(otro);
      }
      if (otro.unidadAprendizaje == examen.unidadAprendizaje) {
        mismaMateria.add(otro);
      }
    }

    if (!context.mounted) {
      return;
    }
    if (traslapes.isNotEmpty || mismaMateria.isNotEmpty) {
      final bool cambiar =
          await _confirmarConflicto(context, traslapes, mismaMateria);
      if (!cambiar || !context.mounted) {
        return;
      }
      final Map<String, Examen> aReemplazar = <String, Examen>{};
      for (final Examen e in <Examen>[...traslapes, ...mismaMateria]) {
        aReemplazar[e.id] = e;
      }
      for (final Examen e in aReemplazar.values) {
        if (!context.mounted || ref.read(idCuentaActivaProvider) != cuentaId) {
          return;
        }
        await _quitarUno(ref, e, cuentaId);
      }
    }

    if (!context.mounted || ref.read(idCuentaActivaProvider) != cuentaId) {
      return;
    }
    await ref
        .read(favoritosExamenesProvider(cuentaId).notifier)
        .alternar(examen.id);

    ResultadoCalendario telefono;
    try {
      telefono =
          await sl<CalendarioTelefonoService>().agregar(examen, cuentaId);
    } on Exception {
      telefono = ResultadoCalendario.error;
    }

    bool recordatorioOk = false;
    if (notificacionesActivas &&
        context.mounted &&
        ref.read(idCuentaActivaProvider) == cuentaId) {
      try {
        recordatorioOk = await ref
            .read(recordatorioExamenProvider.notifier)
            .activar(examen, cuentaId,
                anticipacion: Duration(hours: anticipacionHoras));
      } on Exception {
        recordatorioOk = false;
      }
    }

    if (!context.mounted) {
      return;
    }
    _mostrarAviso(
      context,
      _mensajeAgregado(telefono, recordatorioOk, anticipacionHoras),
    );
  }

  String _mensajeAgregado(
    ResultadoCalendario telefono,
    bool recordatorioOk,
    int anticipacionHoras,
  ) {
    final String rec = recordatorioOk
        ? ' y te recordaremos $anticipacionHoras h antes del examen'
        : '';
    switch (telefono) {
      case ResultadoCalendario.ok:
        return 'Se añadió a Mis ETS y al calendario del teléfono$rec.';
      case ResultadoCalendario.sinPermiso:
        return 'Se añadió a Mis ETS$rec. Concede el permiso de Calendario '
            'para guardarlo también en el teléfono.';
      case ResultadoCalendario.sinCalendario:
        return 'Se añadió a Mis ETS$rec. No se encontró un calendario en el '
            'teléfono donde escribir.';
      case ResultadoCalendario.error:
        return 'Se añadió a Mis ETS$rec. No se pudo escribir en el calendario '
            'del teléfono.';
    }
  }

  Future<bool> _confirmarConflicto(
    BuildContext context,
    List<Examen> traslapes,
    List<Examen> mismaMateria,
  ) async {
    String linea(Examen e) =>
        '${DateFormatter.fechaCorta(e.fecha)} · ${DateFormatter.hora(e.fecha)} h '
        '(${e.turno.etiqueta})';

    final StringBuffer mensaje = StringBuffer();
    if (traslapes.isNotEmpty) {
      mensaje.writeln('Se traslapa en horario con:');
      for (final Examen e in traslapes) {
        mensaje.writeln('•  ${e.unidadAprendizaje}\n   ${linea(e)}');
      }
    }
    if (mismaMateria.isNotEmpty) {
      if (mensaje.isNotEmpty) {
        mensaje.writeln();
      }
      mensaje.writeln('Ya agregaste esta materia en otro horario:');
      for (final Examen e in mismaMateria) {
        mensaje.writeln('•  ${linea(e)}');
      }
    }

    final String etiquetaCambiar;
    if (traslapes.isNotEmpty) {
      etiquetaCambiar = traslapes.length == 1
          ? 'Cambiar «${traslapes.first.unidadAprendizaje}» por este'
          : 'Reemplazar los exámenes en conflicto';
    } else {
      etiquetaCambiar = 'Cambiar por este horario';
    }

    final bool? cambiar = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: const Text('Posible conflicto'),
        content: SingleChildScrollView(
          child: Text(mensaje.toString().trimRight()),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(etiquetaCambiar),
          ),
        ],
      ),
    );
    return cambiar ?? false;
  }

  Future<void> _quitarDelCalendario(BuildContext context, WidgetRef ref) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    await _quitarUno(ref, examen, cuentaId);
    if (!context.mounted) {
      return;
    }
    _mostrarAviso(
      context,
      'Quitado de Mis ETS y cancelamos el recordatorio',
    );
  }

  Future<void> _quitarUno(WidgetRef ref, Examen e, String cuentaId) async {
    final FavoritosExamenes favoritos =
        ref.read(favoritosExamenesProvider(cuentaId).notifier);
    final RecordatorioExamen recordatorio =
        ref.read(recordatorioExamenProvider.notifier);
    await ref.read(seguimientoEtsProvider.notifier).eliminar(e.id);
    await favoritos.alternar(e.id);
    try {
      await sl<CalendarioTelefonoService>().quitar(e.id, cuentaId);
    } on Exception {
      // Si no se pudo borrar del teléfono, igual se quitó de la app.
    }
    try {
      await recordatorio.cancelar(e, cuentaId);
    } on Exception {
      // El recordatorio pudo no existir; se ignora.
    }
  }

  void _mostrarAviso(BuildContext context, String mensaje) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }
}

class _DialogoControlSeguimiento extends StatefulWidget {
  const _DialogoControlSeguimiento({required this.actual});

  final SeguimientoExamen actual;

  @override
  State<_DialogoControlSeguimiento> createState() =>
      _DialogoControlSeguimientoState();
}

class _DialogoControlSeguimientoState
    extends State<_DialogoControlSeguimiento> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _folioCtrl;
  late final TextEditingController _califCtrl;
  late final TextEditingController _notasCtrl;

  @override
  void initState() {
    super.initState();
    _folioCtrl = TextEditingController(text: widget.actual.folioSaes);
    _califCtrl = TextEditingController(
      text: widget.actual.calificacion?.toString() ?? '',
    );
    _notasCtrl = TextEditingController(text: widget.actual.notas);
  }

  @override
  void dispose() {
    _folioCtrl.dispose();
    _califCtrl.dispose();
    _notasCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Control del ETS'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                controller: _folioCtrl,
                decoration: const InputDecoration(
                  labelText: 'Folio SAES / Referencia de pago',
                  hintText: 'Ej. ETS-2026-0412',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _califCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Calificación obtenida (0 a 10)',
                  hintText: 'Opcional · mínimo aprobatorio 6',
                ),
                validator: (String? valor) {
                  final String limpia = (valor ?? '').trim().replaceAll(',', '.');
                  if (limpia.isEmpty) {
                    return null;
                  }
                  final double? numero = double.tryParse(limpia);
                  if (numero == null || numero < 0 || numero > 10) {
                    return 'La calificación debe estar entre 0 y 10';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notasCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notas o temas de estudio',
                  hintText: 'Ej. Llevar práctica de laboratorio',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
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

  void _guardar() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final String textoCalif = _califCtrl.text.trim().replaceAll(',', '.');
    final double? calif =
        textoCalif.isEmpty ? null : double.tryParse(textoCalif);
    Navigator.of(context).pop(
      widget.actual.copyWith(
        folioSaes: _folioCtrl.text.trim(),
        calificacion: calif,
        limpiarCalificacion: textoCalif.isEmpty,
        notas: _notasCtrl.text.trim(),
      ),
    );
  }
}
