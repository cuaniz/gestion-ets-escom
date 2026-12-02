import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/media/media_picker_service.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';

/// Tarjeta de **seguimiento del trámite** de un ETS agregado a *Mis ETS*:
/// paso actual (inscripción, pago, etc.), comprobante impreso, folio,
/// calificación, notas y la foto del comprobante de pago (cámara o galería).
class TarjetaSeguimientoTramite extends ConsumerWidget {
  const TarjetaSeguimientoTramite({super.key, required this.seguimiento});

  final SeguimientoExamen seguimiento;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _tarjeta(context, ref, seguimiento);

  Widget _tarjeta(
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
                onPressed: () =>
                    _quitarFotoComprobante(context, ref, seguimiento),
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
      final String? ruta =
          await ref.read(mediaPickerServiceProvider).seleccionarImagen(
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
        await ref
            .read(mediaPickerServiceProvider)
            .eliminarArchivoLocal(anterior);
      }
      if (context.mounted) {
        _mostrarAviso(
            context, 'Comprobante guardado en el seguimiento del ETS');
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
    await ref.read(mediaPickerServiceProvider).eliminarArchivoLocal(anterior);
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
                  final String limpia =
                      (valor ?? '').trim().replaceAll(',', '.');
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
