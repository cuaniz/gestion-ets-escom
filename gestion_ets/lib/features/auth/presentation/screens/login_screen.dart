import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/marca_ipn.dart';
import '../../../../routing/app_router.dart';
import '../../domain/entities/usuario.dart';
import '../providers/auth_provider.dart';
import '../widgets/login_form.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool cargando = ref.watch(sesionAuthProvider).isLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('Iniciar sesión')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const EncabezadoMarca(
                  titulo: 'Gestión de ETS',
                  subtitulo: 'Entra con tu correo y contraseña.',
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        LoginForm(
                          cargando: cargando,
                          onEnviar: (String usuario, String contrasena) =>
                              _iniciarSesion(context, ref, usuario, contrasena),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: cargando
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
                  onPressed: cargando
                      ? null
                      : () =>
                          Navigator.of(context).pushNamed(RutasApp.registro),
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

  Future<void> _iniciarSesion(
    BuildContext context,
    WidgetRef ref,
    String usuario,
    String contrasena,
  ) async {
    if (ref.read(sesionAuthProvider).isLoading) return;
    await ref.read(sesionAuthProvider.notifier).iniciarSesion(
          nombreUsuario: usuario,
          contrasena: contrasena,
        );
    if (!context.mounted) return;
    final AsyncValue<Usuario?> sesion = ref.read(sesionAuthProvider);
    if (sesion.error case final Failure error) {
      mostrarErrorEnSnackbar(context, error);
    }
  }
}
