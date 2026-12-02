import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../routing/app_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/launcher_helper.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/marca_ipn.dart';
import '../../../agenda/presentation/providers/agenda_provider.dart';
import '../../domain/entities/ets_proceso_models.dart';
import '../../domain/services/calculadora_ets.dart';
import '../providers/ets_proceso_provider.dart';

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

  bool _cursadaPreviamente = true;
  bool _inscritoODictamen = true;
  bool _sinTraslapes = true;

  @override
  Widget build(BuildContext context) {
    final ConvocatoriaEts convocatoria = ref.watch(convocatoriaEtsProvider);
    final Map<String, bool> checklist = ref.watch(checklistEtsProvider);
    final bool tieneSesion = ref.watch(idCuentaActivaProvider) != null;
    final int misEtsCount =
        ref.watch(ref.watch(agendaCuentaActivaProvider)).valueOrNull?.length ??
            0;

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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: <Widget>[
          _tarjetaConvocatoria(context, convocatoria),
          const SizedBox(height: 16),
          _tarjetaCalculadoraPago(context, convocatoria, misEtsCount),
          const SizedBox(height: 16),
          _tarjetaChecklist(context, checklist, tieneSesion),
          const SizedBox(height: 16),
          _tarjetaVerificadorReglamento(context),
          const SizedBox(height: 16),
          _tarjetaPreguntasFrecuentes(context),
          const SizedBox(height: 16),
          _tarjetaEnlacesOficiales(context, convocatoria),
        ],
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
                  'Registro en SAES',
                  c.fechasRegistroSaes,
                ),
                const SizedBox(height: 10),
                _filaDato(
                  context,
                  Icons.receipt_long_rounded,
                  'Pago y validación',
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
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
    Map<String, bool> checklist,
    bool tieneSesion,
  ) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final int total = ChecklistOficialEts.pasos.length;
    final int completados = ChecklistOficialEts.pasos
        .where((PasoChecklistInfo p) => checklist[p.id] ?? false)
        .length;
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
                    'Checklist de trámite ETS',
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
            for (final PasoChecklistInfo paso in ChecklistOficialEts.pasos)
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

  Widget _tarjetaVerificadorReglamento(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final ResultadoElegibilidadEts resultado = CalculadoraEts.evaluarElegibilidad(
      cursadaPreviamente: _cursadaPreviamente,
      inscritoODictamen: _inscritoODictamen,
      sinTraslapes: _sinTraslapes,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.gavel_rounded, color: esquema.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Verificador rápido (Reglamento IPN)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ya cursé la materia previamente'),
              subtitle: const Text('Aparece como no acreditada en SAES'),
              value: _cursadaPreviamente,
              onChanged: (bool v) => setState(() => _cursadaPreviamente = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Estoy inscrito o tengo dictamen COSIE/CGC'),
              subtitle: const Text('Estatus vigente en el semestre actual'),
              value: _inscritoODictamen,
              onChanged: (bool v) => setState(() => _inscritoODictamen = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mis ETS no se traslapan en horario'),
              subtitle: const Text('Horarios distintos entre materias'),
              value: _sinTraslapes,
              onChanged: (bool v) => setState(() => _sinTraslapes = v),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: resultado.esElegible
                    ? esquema.primaryContainer.withValues(alpha: 0.6)
                    : esquema.errorContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    resultado.esElegible
                        ? Icons.verified_rounded
                        : Icons.warning_amber_rounded,
                    color: resultado.esElegible
                        ? esquema.primary
                        : esquema.error,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          resultado.titulo,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          resultado.detalle,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Acción sugerida: ${resultado.recomendacion}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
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

  Widget _tarjetaPreguntasFrecuentes(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: <Widget>[
                  Icon(Icons.help_outline_rounded, color: esquema.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Reglas clave de los ETS (IPN)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
            ),
            const ExpansionTile(
              title: Text('ETS Ordinario vs. Especial (Fuera de calendario)'),
              childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
              children: <Widget>[
                Text(
                  'Los ETS Ordinarios se aplican al cierre de cada semestre '
                  'según el calendario oficial del IPN. Los ETS Especiales o '
                  'fuera de calendario atienden convocatorias específicas '
                  '(como dictámenes de COSIE/CGC o última oportunidad) con '
                  'fechas particulares publicadas por Gestión Escolar.',
                ),
              ],
            ),
            const ExpansionTile(
              title: Text('¿Qué hago si se traslapan dos ETS en SAES?'),
              childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
              children: <Widget>[
                Text(
                  'Verifica en la pestaña "Buscar" si la unidad de aprendizaje '
                  'se oferta en el otro turno (Matutino o Vespertino). Durante '
                  'el periodo de registro en SAES puedes ajustar el turno; si '
                  'el sistema no te permite moverlo, acude a Gestión Escolar '
                  'de ESCOM con tu comprobante para solicitar el ajuste.',
                ),
              ],
            ),
            const ExpansionTile(
              title: Text('Escala de calificación y requisitos el día del examen'),
              childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
              children: <Widget>[
                Text(
                  'La escala oficial de acreditación del IPN es de 0 a 10, '
                  'siendo 6 la calificación mínima aprobatoria. El día del ETS '
                  'llega 20 minutos antes con credencial vigente del IPN '
                  '(o INE) y comprobante de registro SAES impreso. Si no te '
                  'presentas se registra NP (No Presentó).',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaEnlacesOficiales(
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
                Icon(Icons.public_rounded, color: esquema.primary),
                const SizedBox(width: 8),
                Text(
                  'Portales y contacto oficial',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _enlace(
              context,
              icono: Icons.school_outlined,
              titulo: 'Portal oficial ESCOM-IPN',
              subtitulo: 'Avisos y convocatorias · escom.ipn.mx',
              onTap: () => _ejecutar(
                context,
                () => LauncherHelper.abrirUrl(AppConstants.urlPortalEscom),
              ),
            ),
            _enlace(
              context,
              icono: Icons.computer_rounded,
              titulo: 'SAES ESCOM',
              subtitulo: 'Registro de ETS y consulta de Estado General',
              onTap: () => _ejecutar(
                context,
                () => LauncherHelper.abrirUrl(AppConstants.urlSaesEscom),
              ),
            ),
            _enlace(
              context,
              icono: Icons.location_on_outlined,
              titulo: 'Ubicación de ESCOM (Zacatenco)',
              subtitulo: 'Abrir campus en Google Maps',
              onTap: () => _ejecutar(
                context,
                () => LauncherHelper.abrirMapa(AppConstants.urlMapaEscom),
              ),
            ),
            _enlace(
              context,
              icono: Icons.menu_book_outlined,
              titulo: 'Normatividad del IPN',
              subtitulo: 'Reglamento General de Estudios',
              onTap: () => _ejecutar(
                context,
                () => LauncherHelper.abrirUrl(AppConstants.urlReglamentoIpn),
              ),
            ),
            _enlace(
              context,
              icono: Icons.support_agent_outlined,
              titulo: 'Contactar a Gestión Escolar / Soporte',
              subtitulo: convocatoria.correoGestionEscolar,
              onTap: () => _ejecutar(
                context,
                () => LauncherHelper.enviarCorreoSoporte(
                  correoDestino: convocatoria.correoGestionEscolar,
                  asunto: 'Consulta sobre trámite de ETS — ESCOM IPN',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _enlace(
    BuildContext context, {
    required IconData icono,
    required String titulo,
    required String subtitulo,
    required VoidCallback onTap,
  }) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: esquema.primaryContainer,
        foregroundColor: esquema.onPrimaryContainer,
        child: Icon(icono, size: 20),
      ),
      title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitulo),
      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
      onTap: onTap,
    );
  }

  Future<void> _ejecutar(
    BuildContext context,
    Future<void> Function() accion,
  ) async {
    try {
      await accion();
    } on Failure catch (f) {
      if (context.mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }
}

