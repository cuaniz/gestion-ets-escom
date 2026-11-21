import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/widgets/loading_view.dart';
import '../features/admin_shell/presentation/screens/admin_panel_screen.dart';
import '../features/auth/domain/entities/usuario.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/recover_password_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/home/presentation/screens/inicio_shell.dart';
import '../features/profile/presentation/screens/perfil_screen.dart';

/// Nombres de ruta de la aplicación, centralizados para evitar literales
/// dispersos por las pantallas.
abstract final class RutasApp {
  static const String inicio = '/';
  static const String acceso = '/admin';
  static const String panel = '/admin/panel';
  static const String login = '/login';
  static const String registro = '/registro';
  static const String recuperar = '/recuperar';
  static const String perfil = '/perfil';
}

/// Generador de rutas con nombre de la aplicación.
abstract final class AppRouter {
  static Route<dynamic> generarRuta(RouteSettings configuracion) {
    switch (configuracion.name) {
      case RutasApp.acceso:
        return MaterialPageRoute<void>(
          settings: configuracion,
          builder: (_) => const _PuertaAdministrativa(),
        );
      case RutasApp.panel:
        return MaterialPageRoute<void>(
          settings: configuracion,
          builder: (_) => const AdminPanelScreen(),
        );
      case RutasApp.login:
        return MaterialPageRoute<void>(
          settings: configuracion,
          builder: (_) => const LoginScreen(modoAdministrativo: false),
        );
      case RutasApp.registro:
        final bool preferirAdmin = configuracion.arguments == true;
        return MaterialPageRoute<void>(
          settings: configuracion,
          builder: (_) => RegisterScreen(preferirRolAdmin: preferirAdmin),
        );
      case RutasApp.recuperar:
        return MaterialPageRoute<void>(
          settings: configuracion,
          builder: (_) => const RecoverPasswordScreen(),
        );
      case RutasApp.perfil:
        return MaterialPageRoute<void>(
          settings: configuracion,
          builder: (_) => const PerfilScreen(),
        );
      case RutasApp.inicio:
      default:
        return MaterialPageRoute<void>(
          settings: configuracion,
          builder: (_) => const InicioShell(),
        );
    }
  }
}

/// "Puerta" del Módulo Administrativo: verifica sesión JWT vigente y rol
/// administrativo (`Administrador` o `Capturista`).
class _PuertaAdministrativa extends ConsumerWidget {
  const _PuertaAdministrativa();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Usuario?> sesion = ref.watch(sesionAuthProvider);

    return sesion.when(
      loading: () => const Scaffold(
        body: LoadingView(mensaje: 'Verificando sesión JWT…'),
      ),
      error: (Object _, StackTrace __) =>
          const LoginScreen(modoAdministrativo: true),
      data: (Usuario? usuario) {
        if (usuario == null) {
          return const LoginScreen(modoAdministrativo: true);
        }
        if (usuario.rol.esAdministrativo) {
          return const AdminPanelScreen();
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Acceso administrativo')),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 44,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Tu sesión actual es de rol Estudiante',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Para administrar exámenes, catálogos y convocatoria '
                          'inicia sesión o registra una cuenta con rol Administrador.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () async {
                            await ref
                                .read(sesionAuthProvider.notifier)
                                .cerrarSesion();
                          },
                          icon: const Icon(Icons.switch_account_rounded),
                          label: const Text('Cambiar a cuenta administrativa'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Volver'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
