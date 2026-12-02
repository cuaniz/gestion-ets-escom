import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/widgets/loading_view.dart';
import '../core/widgets/marca_ipn.dart';
import '../features/admin_shell/presentation/screens/admin_panel_screen.dart';
import '../features/auth/domain/entities/usuario.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/recover_password_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/home/presentation/screens/inicio_shell.dart';
import '../features/profile/presentation/screens/perfil_screen.dart';

abstract final class RutasApp {
  static const String inicio = '/';
  static const String login = '/login';
  static const String registro = '/registro';
  static const String recuperar = '/recuperar';
  static const String perfil = '/perfil';
}

abstract final class AppRouter {
  static Route<void> generarRuta(
    RouteSettings configuracion, {
    bool prepararDemo = false,
  }) {
    return MaterialPageRoute<void>(
      settings: configuracion,
      builder: (_) => switch (configuracion.name) {
        RutasApp.login => const LoginScreen(),
        RutasApp.registro => const RegisterScreen(),
        RutasApp.recuperar => const RecoverPasswordScreen(),
        RutasApp.perfil => const PerfilScreen(),
        _ => _EntradaApp(prepararDemo: prepararDemo),
      },
    );
  }
}

class _EntradaApp extends ConsumerStatefulWidget {
  const _EntradaApp({required this.prepararDemo});

  final bool prepararDemo;

  @override
  ConsumerState<_EntradaApp> createState() => _EntradaAppState();
}

class _EntradaAppState extends ConsumerState<_EntradaApp> {
  bool _invitado = false;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<Usuario?> sesion = ref.watch(sesionAuthProvider);
    final Usuario? usuario = sesion.valueOrNull;
    ref.listen(idCuentaActivaProvider, (_, cuentaId) {
      if (cuentaId != null) _invitado = false;
      // La entrada es la primera ruta e integra el destino de cada rol.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).popUntil((Route<dynamic> ruta) => ruta.isFirst);
        }
      });
    });

    if (usuario != null) {
      if (usuario.rol.esAdministrativo) {
        return AdminPanelScreen(key: ValueKey(usuario.id));
      }
      return InicioShell(key: ValueKey('cuenta:${usuario.id}'));
    }
    if (_invitado) {
      return const InicioShell(key: ValueKey('invitado'));
    }
    if (sesion.isLoading && !sesion.hasValue) {
      return const Scaffold(body: LoadingView(mensaje: 'Verificando sesión…'));
    }

    final bool puedePrepararDemo = widget.prepararDemo &&
        (ref.watch(existeAdministradorDemoProvider).valueOrNull == false);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const EncabezadoMarca(
                    titulo: 'Gestión de ETS',
                    subtitulo:
                        'Consulta la oferta y organiza tus exámenes de la ESCOM.',
                  ),
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushNamed(RutasApp.login),
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Iniciar sesión'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushNamed(RutasApp.registro),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Crear cuenta'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _invitado = true),
                    child: const Text('Continuar como invitado'),
                  ),
                  if (puedePrepararDemo)
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const RegisterScreen(prepararDemo: true),
                        ),
                      ),
                      child: const Text('Preparar administrador de demo'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
