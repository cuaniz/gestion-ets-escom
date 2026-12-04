import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../routing/app_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/dependencias_providers.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/launcher_helper.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../agenda/domain/resumen_mis_ets.dart' show seTraslapan;
import '../../../agenda/presentation/providers/agenda_provider.dart';
import '../../../catalogs/domain/entities/salon.dart';
import '../../../catalogs/presentation/providers/catalogo_provider.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../export/domain/calendario_telefono_service.dart';
import '../../../export/domain/ics_export_service.dart';
import '../../../plan_estudio/presentation/tarjeta_plan_estudio.dart';
import '../../../grupos/presentation/tarjeta_grupos_estudio.dart';
import '../../../tips/presentation/tarjeta_tips_materia.dart';
import '../../../tutor/presentation/tutor_screen.dart';
import '../../../ubicacion/presentation/esquema_ubicacion_salon.dart';
import '../widgets/tarjeta_historial_cambios.dart';
import '../../../favorites/presentation/providers/favoritos_provider.dart';
import '../../../notifications/presentation/providers/notificacion_provider.dart';
import '../../domain/entities/examen.dart';
import '../providers/examen_search_provider.dart';
import '../widgets/material_profesor.dart';
import '../widgets/tarjeta_info_examen.dart';
import '../widgets/tarjeta_seguimiento_tramite.dart';

/// Detalle de un examen: información completa de ESCOM-IPN (academia, tipo de
/// ETS, indicaciones, salón, horario) y acciones. **Agregar a mis ETS y
/// recordarme** lo guarda en *Mis ETS*, lo escribe en el **calendario del
/// teléfono** y programa la **notificación local** con la anticipación elegida;
/// si hay traslape o ya está esa materia, ofrece *cambiar* en vez de duplicar.
/// Incluye **correo al coordinador** (con asunto prellenado), **ubicación en
/// mapa**, **seguimiento del trámite** y **contacto con Gestión Escolar**.
/// Asunto del correo al coordinador, p. ej.
/// `ETS Sistemas Operativos (ISC, plan 2020) - periodo 2026-2`.
String asuntoCorreoCoordinador(Examen examen) {
  final String carrera = <String>[
    examen.carreraId.toUpperCase(),
    if (examen.plan.isNotEmpty) 'plan ${examen.plan}',
  ].join(', ');
  return 'ETS ${examen.unidadAprendizaje} ($carrera)'
      '${examen.periodo.isEmpty ? '' : ' - periodo ${examen.periodo}'}';
}

/// Cuerpo inicial del correo: saludo y datos del examen; el alumno completa
/// su nombre, boleta y su duda.
String cuerpoCorreoCoordinador(Examen examen) =>
    'Buen día, ${examen.profesorEvaluador}:\n\n'
    'Le escribo sobre el ETS de ${examen.unidadAprendizaje} '
    'del ${DateFormatter.fechaLarga(examen.fecha)} '
    'a las ${DateFormatter.hora(examen.fecha)} h.\n\n'
    '\n\n'
    'Nombre: \n'
    'Boleta: \n';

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
    final AsyncValue<Set<String>> enCalendario =
        ref.watch(ref.watch(favoritosCuentaActivaProvider));
    final bool tieneSesion = ref.watch(idCuentaActivaProvider) != null;
    final bool esEnCalendario =
        enCalendario.valueOrNull?.contains(examen.id) ?? false;
    final Set<int> anticipaciones = ref.watch(anticipacionesRecordatorioProvider);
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
        TarjetaInfoExamen(
          examen: examen,
          horarioCompleto: horarioCompleto,
          pasoSeguimiento: esEnCalendario ? seguimiento.paso : null,
        ),
        if (examen.cambios.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          TarjetaHistorialCambios(cambios: examen.cambios),
        ],
        const SizedBox(height: 16),
        SeccionMaterialProfesor(examen: examen),
        // Esquema del edificio y piso (solo si el salón trae código).
        TarjetaUbicacionSalon(examen: examen, margenSuperior: 16),
        if (examen.tieneGuia) ...<Widget>[
          const SizedBox(height: 16),
          TarjetaTutorIa(
            materia: examen.unidadAprendizaje,
            guiaUrl: examen.guiaUrl,
          ),
        ],
        const SizedBox(height: 16),
        TarjetaTipsMateria(materia: examen.unidadAprendizaje),
        // Los grupos son por periodo; los ETS de ejemplo no tienen periodo.
        if (examen.periodo.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          TarjetaGruposEstudio(
            materia: examen.unidadAprendizaje,
            periodo: examen.periodo,
          ),
        ],
        const SizedBox(height: 16),
        _seccionAcciones(
          context,
          ref,
          tieneSesion,
          esEnCalendario,
          anticipaciones,
          notificacionesActivas,
          urlMapaSalon,
          convocatoria,
        ),
        if (esEnCalendario) ...<Widget>[
          const SizedBox(height: 16),
          TarjetaPlanEstudio(examen: examen),
          const SizedBox(height: 16),
          TarjetaSeguimientoTramite(seguimiento: seguimiento),
        ],
      ],
    );
  }

  Widget _seccionAcciones(
    BuildContext context,
    WidgetRef ref,
    bool tieneSesion,
    bool esEnCalendario,
    Set<int> anticipaciones,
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
                    FilterChip(
                      label: Text(h >= 24 ? '${h ~/ 24} d' : '$h h'),
                      selected: anticipaciones.contains(h),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) async {
                        final String? cuentaId =
                            ref.read(idCuentaActivaProvider);
                        if (cuentaId == null) return;
                        await ref
                            .read(anticipacionesRecordatorioProvider.notifier)
                            .alternar(h);
                        if (esEnCalendario &&
                            notificacionesActivas &&
                            context.mounted &&
                            ref.read(idCuentaActivaProvider) == cuentaId) {
                          await ref
                              .read(recordatorioExamenProvider.notifier)
                              .activar(examen, cuentaId,
                                  horas: ref.read(anticipacionesRecordatorioProvider));
                          if (context.mounted) {
                            _mostrarAviso(context, 'Recordatorios actualizados.');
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
                  anticipaciones,
                  notificacionesActivas,
                ),
                icon: const Icon(Icons.event_available_outlined),
                label: const Text('Agregar a Mis ETS y recordarme'),
              ),
            if (examen.coordinadorCorreo.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _escribirAlCoordinador(context),
                icon: const Icon(Icons.mail_outline_rounded),
                label: const Text('Escribir al coordinador'),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _exportarIcs(context),
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('Exportar a calendario (.ics)'),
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
        'Carrera: ${examen.carreraNombre}'
        '${examen.tieneSemestre ? ' (${examen.semestre}.º sem)' : ''}\n'
        'Fecha: ${DateFormatter.fechaLarga(examen.fecha)}\n'
        'Horario: ${DateFormatter.hora(examen.fecha)} – ${DateFormatter.hora(fin)} h (${examen.turno.etiqueta})\n'
        'Salón: ${examen.salonNombre}\n'
        'Coordinador: ${examen.profesorEvaluador}';
    await Share.share(texto, subject: 'ETS · ${examen.unidadAprendizaje}');
  }

  Future<void> _escribirAlCoordinador(BuildContext context) async {
    try {
      await LauncherHelper.enviarCorreoSoporte(
        correoDestino: examen.coordinadorCorreo,
        asunto: asuntoCorreoCoordinador(examen),
        cuerpo: cuerpoCorreoCoordinador(examen),
      );
    } on Failure catch (f) {
      if (context.mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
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
    Set<int> anticipaciones,
    bool notificacionesActivas,
  ) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    final List<Examen> agregados =
        await ref.read(ref.read(agendaCuentaActivaProvider).future);

    final List<Examen> traslapes = <Examen>[];
    final List<Examen> mismaMateria = <Examen>[];
    for (final Examen otro in agregados) {
      if (otro.id == examen.id) {
        continue;
      }
      if (seTraslapan(examen, otro)) {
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
      telefono = await ref
          .read(calendarioTelefonoServiceProvider)
          .agregar(examen, cuentaId);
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
            .activar(examen, cuentaId, horas: anticipaciones);
      } on Exception {
        recordatorioOk = false;
      }
    }

    if (!context.mounted) {
      return;
    }
    _mostrarAviso(
      context,
      _mensajeAgregado(telefono, recordatorioOk, anticipaciones),
    );
  }

  String _mensajeAgregado(
    ResultadoCalendario telefono,
    bool recordatorioOk,
    Set<int> anticipaciones,
  ) {
    final List<int> horas = anticipaciones.toList()..sort((int a, int b) => b - a);
    final String rec = recordatorioOk
        ? ' y te recordaremos ${horas.map((int h) => h >= 24 ? '${h ~/ 24} d' : '$h h').join(' y ')} antes'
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
      mensaje.writeln('Cae el mismo día y turno que:');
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

  /// Comparte el `.ics` de este examen (Google Calendar, Outlook, etc.).
  Future<void> _exportarIcs(BuildContext context) async {
    try {
      await IcsExportService.exportarExamen(examen);
    } on Exception {
      if (context.mounted) {
        _mostrarAviso(context, 'No se pudo exportar el examen.');
      }
    }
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
      await ref.read(calendarioTelefonoServiceProvider).quitar(e.id, cuentaId);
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
