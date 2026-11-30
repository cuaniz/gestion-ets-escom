import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/security/jwt_token_service.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';

/// Pantalla de **Configuración** de la app, separada de los datos de la cuenta:
/// - Apariencia: tema visual (Sistema / Claro / Oscuro).
/// - Recordatorios: activar/pausar avisos y anticipación por defecto.
/// - Seguridad: estado técnico de la sesión (JWT cifrado en Android Keystore).
class ConfiguracionScreen extends ConsumerWidget {
  const ConfiguracionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode modoTema = ref.watch(temaModoProvider);
    final bool notificacionesActivas = ref.watch(notificacionesActivasProvider);
    final int anticipacionHoras = ref.watch(anticipacionRecordatorioProvider);
    final TokenInfo? tokenInfo = ref.watch(tokenSesionInfoProvider).valueOrNull;
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: <Widget>[
          const _Encabezado('Apariencia'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SegmentedButton<ThemeMode>(
              segments: const <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('Sistema'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Claro'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Oscuro'),
                ),
              ],
              selected: <ThemeMode>{modoTema},
              onSelectionChanged: (Set<ThemeMode> sel) =>
                  ref.read(temaModoProvider.notifier).seleccionar(sel.first),
            ),
          ),
          const Divider(height: 24),
          const _Encabezado('Recordatorios'),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Recordatorios de mis ETS'),
            subtitle: const Text('Avisos en el teléfono antes de cada examen'),
            value: notificacionesActivas,
            onChanged: (bool valor) =>
                ref.read(notificacionesActivasProvider.notifier).cambiar(valor),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Avisarme con anticipación de',
              style: texto.labelMedium?.copyWith(color: esquema.onSurfaceVariant),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                for (final int h in AppConstants.opcionesAnticipacionHoras)
                  ChoiceChip(
                    label: Text('$h h'),
                    selected: anticipacionHoras == h,
                    onSelected: notificacionesActivas
                        ? (_) => ref
                            .read(anticipacionRecordatorioProvider.notifier)
                            .seleccionarHoras(h)
                        : null,
                  ),
              ],
            ),
          ),
          if (!notificacionesActivas)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                'Activa los recordatorios para elegir la anticipación.',
                style: texto.bodySmall?.copyWith(color: esquema.outline),
              ),
            ),
          const Divider(height: 32),
          const _Encabezado('Seguridad'),
          ListTile(
            leading: Icon(
              tokenInfo != null
                  ? Icons.verified_user_outlined
                  : Icons.shield_outlined,
            ),
            title: Text(
              tokenInfo != null ? 'Sesión protegida' : 'Sin sesión iniciada',
            ),
            subtitle: Text(
              tokenInfo != null
                  ? 'Token JWT cifrado con AES-256-GCM en Android Keystore · '
                      'vigente hasta ${DateFormatter.fechaCorta(tokenInfo.expiraEn.toLocal())} '
                      '(${tokenInfo.esLocal ? 'HS256 local' : 'servidor HTTPS'})'
                  : 'Las contraseñas se guardan como hash SHA-256 con sal '
                      'aleatoria, nunca en texto plano.',
            ),
          ),
          if (tokenInfo != null)
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: const Text('Vista previa del token'),
              subtitle: Text(
                tokenInfo.vistaPrevia,
                style: texto.bodySmall?.copyWith(fontFamily: 'monospace'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        texto,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
