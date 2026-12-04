import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/dependencias_providers.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/media/media_picker_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../../ubicacion/domain/ubicacion_salon.dart';
import '../../../ubicacion/presentation/esquema_ubicacion_salon.dart';
import '../../../home/presentation/widgets/resumen_inicio.dart'
    show CuentaRegresivaEts;
import '../../domain/dia_examen.dart';
import '../providers/agenda_provider.dart';
import '../providers/dia_examen_provider.dart';

/// **Modo "día del examen"** (F2.2): los ETS de hoy con hora, salón, cuenta
/// regresiva y nota del profesor; el checklist de documentos y **Mis
/// documentos** (fotos del comprobante del SAES y de la ficha de pago).
///
/// Todo sale de lo guardado en el teléfono, así funciona sin internet.
class DiaExamenScreen extends ConsumerWidget {
  const DiaExamenScreen({super.key, this.reloj = DateTime.now});

  /// Hora actual (se cambia en las pruebas).
  final DateTime Function() reloj;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime ahora = reloj();
    final List<Examen> hoy = examenesDelDia(
      ref.watch(ref.watch(agendaCuentaActivaProvider)).valueOrNull ??
          const <Examen>[],
      ahora,
    );
    final GuiaTramite guia = ref.watch(guiaTramiteProvider);
    final Map<String, bool> marcados = ref.watch(checklistDocumentosProvider);
    final bool tieneSesion = ref.watch(idCuentaActivaProvider) != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(hoy.isEmpty ? 'Mis documentos' : 'Hoy es tu ETS'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          if (hoy.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.event_available_rounded),
                title: Text('Hoy no tienes ETS'),
                subtitle: Text(
                  'El día de tu examen esta pantalla se abre sola con tu '
                  'hora, salón y documentos.',
                ),
              ),
            ),
          for (final Examen e in hoy) ...<Widget>[
            _TarjetaExamenDeHoy(examen: e, ahora: ahora, reloj: reloj),
            const SizedBox(height: 12),
          ],
          if (hoy.isNotEmpty) ...<Widget>[
            _Titulo(
              icono: Icons.checklist_rounded,
              texto: 'Antes de salir',
              extra: '${guia.documentos.where((DocumentoRequisito d) => marcados[d.id] ?? false).length}'
                  ' / ${guia.documentos.length}',
            ),
            Card(
              child: Column(
                children: <Widget>[
                  for (final DocumentoRequisito d in guia.documentos)
                    CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      value: marcados[d.id] ?? false,
                      onChanged: tieneSesion
                          ? (_) => ref
                              .read(checklistDocumentosProvider.notifier)
                              .alternar(d.id)
                          : null,
                      title: Text(d.titulo),
                      subtitle:
                          d.descripcion.isEmpty ? null : Text(d.descripcion),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          const _Titulo(
            icono: Icons.folder_shared_outlined,
            texto: 'Mis documentos',
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Las fotos se guardan solo en este teléfono y se ven sin '
              'internet.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (!tieneSesion)
            const Text('Inicia sesión para guardar tus documentos.')
          else
            for (final DocumentoPersonal d in DocumentoPersonal.values)
              _TarjetaDocumentoPersonal(documento: d),
        ],
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo({required this.icono, required this.texto, this.extra});

  final IconData icono;
  final String texto;
  final String? extra;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        children: <Widget>[
          Icon(icono, color: esquema.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (extra != null)
            Text(
              extra!,
              style: TextStyle(
                color: esquema.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class _TarjetaExamenDeHoy extends StatelessWidget {
  const _TarjetaExamenDeHoy({
    required this.examen,
    required this.ahora,
    required this.reloj,
  });

  final Examen examen;
  final DateTime ahora;
  final DateTime Function() reloj;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    final DateTime fin = examen.fecha
        .add(const Duration(hours: AppConstants.duracionExamenHoras));
    final bool terminado = examenTerminado(examen, ahora);
    final Color sobre =
        terminado ? esquema.onSurface : esquema.onPrimaryContainer;

    Widget fila(IconData icono, String valor, {bool resaltar = false}) =>
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icono, size: 20, color: sobre),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  valor,
                  style: (resaltar ? texto.titleMedium : texto.bodyMedium)
                      ?.copyWith(
                    color: sobre,
                    fontWeight: resaltar ? FontWeight.w800 : null,
                  ),
                ),
              ),
            ],
          ),
        );

    return Card(
      color: terminado ? null : esquema.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    examen.unidadAprendizaje,
                    style: texto.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: sobre,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: terminado ? esquema.outline : esquema.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: terminado
                      ? Text(
                          'Terminado',
                          style: TextStyle(
                            color: esquema.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : CuentaRegresivaEts(
                          fecha: examen.fecha,
                          reloj: reloj,
                          estilo: TextStyle(
                            color: esquema.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            ),
            fila(
              Icons.schedule_rounded,
              '${DateFormatter.hora(examen.fecha)}–${DateFormatter.hora(fin)} h'
              ' · ${examen.turno.etiqueta}',
              resaltar: true,
            ),
            fila(Icons.meeting_room_outlined, examen.salonNombre,
                resaltar: true),
            if (examen.huboCambioDeSalon)
              fila(
                Icons.swap_horiz_rounded,
                'Cambió de salón (antes: ${examen.salonAnterior})',
              ),
            if (interpretarSalon(examen.salonNombre)
                case final UbicacionSalon ubicacion) ...<Widget>[
              const SizedBox(height: 8),
              EsquemaUbicacionSalon(ubicacion: ubicacion),
              const SizedBox(height: 8),
            ],
            if (examen.profesorEvaluador.trim().isNotEmpty)
              fila(Icons.person_outline_rounded,
                  'Coordinador: ${examen.profesorEvaluador}'),
            if (examen.indicaciones.trim().isNotEmpty)
              fila(Icons.info_outline_rounded, examen.indicaciones),
            if (examen.tieneNota) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: esquema.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Nota del profesor',
                      style: texto.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(examen.notaProfesor),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Foto de un documento personal con botones para tomarla, elegirla de la
/// galería, verla en grande o quitarla.
class _TarjetaDocumentoPersonal extends ConsumerWidget {
  const _TarjetaDocumentoPersonal({required this.documento});

  final DocumentoPersonal documento;

  Future<void> _elegir(
    BuildContext context,
    WidgetRef ref,
    OrigenImagen origen,
  ) async {
    try {
      final String? ruta = await ref
          .read(mediaPickerServiceProvider)
          .seleccionarImagen(origen, subcarpeta: 'documentos');
      if (ruta == null) {
        return;
      }
      await ref.read(misDocumentosProvider.notifier).guardar(documento, ruta);
    } on Failure catch (f) {
      if (context.mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }

  void _verEnGrande(BuildContext context, String ruta) => showDialog<void>(
        context: context,
        builder: (BuildContext c) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: Stack(
            children: <Widget>[
              InteractiveViewer(
                child: Image.file(File(ruta), fit: BoxFit.contain),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: IconButton.filledTonal(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.of(c).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? ruta = ref.watch(misDocumentosProvider)[documento];
    final bool hayFoto = ruta != null && File(ruta).existsSync();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              documento.titulo,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              hayFoto ? 'Toca la foto para verla en grande.' : documento.descripcion,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (hayFoto) ...<Widget>[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _verEnGrande(context, ruta),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(
                    File(ruta),
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: () => _elegir(context, ref, OrigenImagen.camara),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: Text(hayFoto ? 'Tomar otra' : 'Cámara'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _elegir(context, ref, OrigenImagen.galeria),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Galería'),
                ),
                if (ruta != null)
                  TextButton.icon(
                    onPressed: () => ref
                        .read(misDocumentosProvider.notifier)
                        .quitar(documento),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Quitar'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
