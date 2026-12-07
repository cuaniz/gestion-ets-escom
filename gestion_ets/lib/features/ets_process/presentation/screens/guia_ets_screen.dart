import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../routing/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/marca_ipn.dart';
import '../../../agenda/domain/resumen_mis_ets.dart';
import '../../../agenda/presentation/providers/agenda_provider.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../domain/entities/ets_proceso_models.dart';
import '../../domain/services/calculadora_ets.dart';
import '../providers/ets_proceso_provider.dart';
import '../widgets/tarjeta_verificador_elegibilidad.dart';
import '../widgets/tarjetas_guia_ets.dart';

/// **Guía ETS · ESCOM-IPN**: concentra la convocatoria vigente, la
/// calculadora de pago compactado, el checklist oficial de 5 pasos, el
/// verificador de elegibilidad según el Reglamento General de Estudios del IPN
/// y los accesos directos a SAES, ESCOM, mapa y Gestión Escolar.
class GuiaEtsScreen extends ConsumerStatefulWidget {
  const GuiaEtsScreen({super.key});

  @override
  ConsumerState<GuiaEtsScreen> createState() => _GuiaEtsScreenState();
}

class _GuiaEtsScreenState extends ConsumerState<GuiaEtsScreen> {
  int _cantidadCalculadora = 1;
  bool _sincronizadoInicial = false;

  @override
  Widget build(BuildContext context) {
    final ConvocatoriaEts convocatoria = ref.watch(convocatoriaEtsProvider);
    final Map<String, bool> checklist = ref.watch(checklistEtsProvider);
    final GuiaTramite guia = ref.watch(guiaTramiteProvider);
    final Map<String, bool> documentos = ref.watch(checklistDocumentosProvider);
    // Descarga la guía publicada (una vez); mientras, se ve la copia guardada.
    ref.watch(sincronizacionGuiaProvider);
    final bool tieneSesion = ref.watch(idCuentaActivaProvider) != null;
    final List<Examen> misEts =
        ref.watch(ref.watch(agendaCuentaActivaProvider)).valueOrNull ??
            const <Examen>[];
    final int misEtsCount = misEts.length;
    final bool hayTraslapes = <bool>[
      for (int i = 0; i < misEts.length; i++)
        for (int j = i + 1; j < misEts.length; j++)
          seTraslapan(misEts[i], misEts[j]),
    ].contains(true);

    if (!_sincronizadoInicial && misEtsCount > 0) {
      _sincronizadoInicial = true;
      _cantidadCalculadora = misEtsCount;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: <Widget>[
            InsigniaEscom(altura: 30),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('Guía de ETS'),
                  Text(
                    'Normatividad y trámite · ESCOM IPN',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xD9FFFFFF),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(sincronizacionGuiaProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: <Widget>[
            _tarjetaConvocatoria(context, convocatoria),
            const SizedBox(height: 16),
            _tarjetaCalculadoraPago(context, convocatoria, misEtsCount),
            const SizedBox(height: 16),
            _tarjetaChecklist(context, guia.pasos, checklist, tieneSesion),
            const SizedBox(height: 16),
            _tarjetaDocumentos(
                context, guia.documentos, documentos, tieneSesion),
            const SizedBox(height: 16),
            TarjetaVerificadorElegibilidad(
              reglas: guia.elegibilidad,
              documentos: guia.documentos,
              hayTraslapes: hayTraslapes,
            ),
            const SizedBox(height: 16),
            const TarjetaPreguntasFrecuentes(),
            const SizedBox(height: 16),
            TarjetaEnlacesOficiales(convocatoria: convocatoria),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaConvocatoria(BuildContext context, ConvocatoriaEts c) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(gradient: AppTheme.gradienteEscom),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.campaign_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c.periodo,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '${CalculadoraEts.formatearPesos(c.costoPorExamen)} / ETS',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Escuela Superior de Cómputo · Instituto Politécnico Nacional',
                  style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 12),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _filaDato(
                  context,
                  Icons.app_registration_rounded,
                  'Inscripción en ventanilla',
                  c.fechasRegistroSaes,
                ),
                const SizedBox(height: 10),
                _filaDato(
                  context,
                  Icons.receipt_long_rounded,
                  'Pago',
                  c.fechasPagoValidacion,
                ),
                const SizedBox(height: 10),
                _filaDato(
                  context,
                  Icons.event_available_rounded,
                  'Aplicación de ETS',
                  c.fechasAplicacion,
                ),
                const Divider(height: 24),
                Text(
                  'Indicaciones generales de ESCOM',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: esquema.primary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  c.indicacionesGenerales,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: esquema.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filaDato(
    BuildContext context,
    IconData icono,
    String etiqueta,
    String valor,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Icon(icono, size: 18, color: esquema.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            etiqueta,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: esquema.onSurfaceVariant,
                ),
          ),
        ),
        Text(
          valor,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }

  Widget _tarjetaCalculadoraPago(
    BuildContext context,
    ConvocatoriaEts convocatoria,
    int misEtsCount,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final double total = CalculadoraEts.calcularPagoCompactado(
      _cantidadCalculadora,
      convocatoria.costoPorExamen,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.calculate_rounded, color: esquema.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Calculadora de pago compactado',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                if (misEtsCount > 0 && _cantidadCalculadora != misEtsCount)
                  TextButton(
                    onPressed: () =>
                        setState(() => _cantidadCalculadora = misEtsCount),
                    child: Text('Usar mis $misEtsCount'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              convocatoria.cuentaPagoInfo,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: esquema.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Text(
                  'Cantidad de ETS:',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const Spacer(),
                IconButton.outlined(
                  tooltip: 'Disminuir',
                  onPressed: _cantidadCalculadora > 1
                      ? () => setState(() => _cantidadCalculadora--)
                      : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    '$_cantidadCalculadora',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: esquema.primary,
                        ),
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Aumentar',
                  onPressed: _cantidadCalculadora < 15
                      ? () => setState(() => _cantidadCalculadora++)
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: esquema.primaryContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Total depósito compactado',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_cantidadCalculadora × ${CalculadoraEts.formatearPesos(convocatoria.costoPorExamen)}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: esquema.onSurfaceVariant,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    CalculadoraEts.formatearPesos(total),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: esquema.primary,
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

  Widget _tarjetaChecklist(
    BuildContext context,
    List<PasoChecklistInfo> pasos,
    Map<String, bool> checklist,
    bool tieneSesion,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final int total = pasos.length;
    final int completados =
        pasos.where((PasoChecklistInfo p) => checklist[p.id] ?? false).length;
    final double progreso = total == 0 ? 0 : completados / total;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.fact_check_rounded, color: esquema.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pasos del trámite',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                if (completados > 0)
                  TextButton(
                    onPressed: () =>
                        ref.read(checklistEtsProvider.notifier).reiniciar(),
                    child: const Text('Reiniciar'),
                  ),
              ],
            ),
            if (!tieneSesion)
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed(RutasApp.login),
                child: const Text('Iniciar sesión para guardar mi progreso'),
              ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progreso,
                      minHeight: 8,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '$completados / $total',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: esquema.primary,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final PasoChecklistInfo paso in pasos)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: checklist[paso.id] ?? false,
                onChanged: tieneSesion
                    ? (_) => ref
                        .read(checklistEtsProvider.notifier)
                        .alternar(paso.id)
                    : null,
                title: Text(
                  paso.titulo,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    decoration: (checklist[paso.id] ?? false)
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                subtitle: Text(
                  '${paso.descripcion}\n(${paso.referencia})',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: esquema.onSurfaceVariant,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaDocumentos(
    BuildContext context,
    List<DocumentoRequisito> documentos,
    Map<String, bool> marcados,
    bool tieneSesion,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final int listos = documentos
        .where((DocumentoRequisito d) => marcados[d.id] ?? false)
        .length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.folder_copy_outlined, color: esquema.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Documentos que debes llevar',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                Text(
                  '$listos / ${documentos.length}',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: esquema.primary,
                      ),
                ),
              ],
            ),
            // Igual que en los pasos: solo aparece si hay algo palomeado.
            if (listos > 0)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey<String>('reiniciar-documentos'),
                  onPressed: () =>
                      ref.read(checklistDocumentosProvider.notifier).reiniciar(),
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('Reiniciar'),
                ),
              ),
            if (!tieneSesion)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Inicia sesión para palomear tus documentos.'),
              ),
            for (final DocumentoRequisito d in documentos)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: marcados[d.id] ?? false,
                onChanged: tieneSesion
                    ? (_) => ref
                        .read(checklistDocumentosProvider.notifier)
                        .alternar(d.id)
                    : null,
                title: Text(d.titulo,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: d.descripcion.isEmpty ? null : Text(d.descripcion),
              ),
          ],
        ),
      ),
    );
  }
}
