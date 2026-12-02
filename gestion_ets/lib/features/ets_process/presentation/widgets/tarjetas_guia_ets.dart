import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/launcher_helper.dart';
import '../../../../core/widgets/error_view.dart';
import '../../domain/entities/ets_proceso_models.dart';
import '../../domain/services/calculadora_ets.dart';

/// Verificador de elegibilidad para presentar un ETS según el Reglamento
/// General de Estudios del IPN. Guarda sus respuestas en su propio estado.
class TarjetaVerificadorReglamento extends StatefulWidget {
  const TarjetaVerificadorReglamento({super.key});

  @override
  State<TarjetaVerificadorReglamento> createState() =>
      _TarjetaVerificadorReglamentoState();
}

class _TarjetaVerificadorReglamentoState
    extends State<TarjetaVerificadorReglamento> {
  bool _cursadaPreviamente = true;
  bool _inscritoODictamen = true;
  bool _sinTraslapes = true;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final ResultadoElegibilidadEts resultado =
        CalculadoraEts.evaluarElegibilidad(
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
                    color:
                        resultado.esElegible ? esquema.primary : esquema.error,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          resultado.titulo,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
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
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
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
}

/// Preguntas frecuentes sobre el trámite de ETS.
class TarjetaPreguntasFrecuentes extends StatelessWidget {
  const TarjetaPreguntasFrecuentes({super.key});

  @override
  Widget build(BuildContext context) {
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
              title:
                  Text('Escala de calificación y requisitos el día del examen'),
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
}

/// Accesos directos a SAES, ESCOM, mapa, reglamento y Gestión Escolar.
class TarjetaEnlacesOficiales extends StatelessWidget {
  const TarjetaEnlacesOficiales({super.key, required this.convocatoria});

  final ConvocatoriaEts convocatoria;

  @override
  Widget build(BuildContext context) {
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
