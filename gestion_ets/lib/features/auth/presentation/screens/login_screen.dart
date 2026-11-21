import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/marca_ipn.dart';
import '../../../../routing/app_router.dart';
import '../../domain/entities/usuario.dart';
import '../providers/auth_provider.dart';
import '../widgets/login_form.dart';

/// Pantalla de **Autenticación (RF1)**: acceso mediante correo/usuario y
/// contraseña encriptada (SHA-256 + sal) con emisión de token **JWT** en
/// Android Keystore, alta de nuevos usuarios y recuperación de contraseña.
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key, this.modoAdministrativo = true});

  /// Cuando es `true` (acceso desde `/admin`), redirige al panel administrativo
  /// si la cuenta tiene rol de Administrador/Capturista.
  final bool modoAdministrativo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Usuario?> sesion = ref.watch(sesionAuthProvider);
    final bool existenUsuarios =
        ref.watch(existenUsuariosProvider).valueOrNull ?? true;
    final ColorScheme esquema = Theme.of(context).colorScheme;

    ref.listen<AsyncValue<Usuario?>>(sesionAuthProvider, (
      AsyncValue<Usuario?>? anterior,
      AsyncValue<Usuario?> actual,
    ) {
      if (actual.hasValue &&
          actual.value != null &&
          anterior?.valueOrNull?.id != actual.value!.id) {
        final Usuario usuario = actual.value!;
        if (modoAdministrativo) {
          if (usuario.rol.esAdministrativo) {
            Navigator.of(context).pushReplacementNamed(RutasApp.panel);
          } else {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                const SnackBar(
                  content: Text(
                    'Sesión iniciada como Estudiante. Para el panel de gestión '
                    'necesitas una cuenta con rol Administrador.',
                  ),
                ),
              );
            Navigator.of(context).pop();
          }
        } else {
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(content: Text('Bienvenido, ${usuario.nombreCompleto}')),
            );
          Navigator.of(context).pop();
        }
      }
      final Object? error = actual.error;
      if (error != null && error is Failure && !actual.isLoading) {
        mostrarErrorEnSnackbar(context, error);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(
          modoAdministrativo ? 'Acceso administrativo' : 'Iniciar sesión',
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                EncabezadoMarca(
                  titulo: 'Gestión de ETS',
                  subtitulo: modoAdministrativo
                      ? 'Inicia sesión para administrar exámenes, catálogos y convocatoria.'
                      : 'Sincroniza tu perfil, avatar y sesión segura con JWT.',
                ),
                const SizedBox(height: 20),
                if (!existenUsuarios) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: esquema.primaryContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.shield_outlined,
                          color: esquema.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Por seguridad no existen contraseñas predeterminadas. '
                            'Registra tu cuenta (Estudiante o Administrador) para comenzar.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        LoginForm(
                          cargando: sesion.isLoading,
                          onEnviar: (String usuario, String contrasena) {
                            ref.read(sesionAuthProvider.notifier).iniciarSesion(
                                  nombreUsuario: usuario,
                                  contrasena: contrasena,
                                );
                          },
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: sesion.isLoading
                                ? null
                                : () => Navigator.of(context)
                                    .pushNamed(RutasApp.recuperar),
                            child: const Text('¿Olvidaste tu contraseña?'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: sesion.isLoading
                      ? null
                      : () => Navigator.of(context).pushNamed(
                            RutasApp.registro,
                            arguments: modoAdministrativo,
                          ),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('Crear cuenta nueva'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
