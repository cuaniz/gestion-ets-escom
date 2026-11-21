import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../domain/usecases/registrar_usuario_usecase.dart';
import '../providers/auth_provider.dart';

/// Pantalla de **Recuperación de contraseña olvidada (RF1 — Control de Sesión)**:
/// 1) Verifica el correo y consulta la pregunta de seguridad de la cuenta.
/// 2) Comprueba la respuesta (comparación segura contra hash) y actualiza la
///    contraseña con nueva sal aleatoria, revocando sesiones anteriores.
class RecoverPasswordScreen extends ConsumerStatefulWidget {
  const RecoverPasswordScreen({super.key});

  @override
  ConsumerState<RecoverPasswordScreen> createState() =>
      _RecoverPasswordScreenState();
}

class _RecoverPasswordScreenState extends ConsumerState<RecoverPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _correoCtrl = TextEditingController();
  final TextEditingController _respuestaCtrl = TextEditingController();
  final TextEditingController _nuevaPassCtrl = TextEditingController();
  final TextEditingController _confirmarPassCtrl = TextEditingController();

  String? _preguntaEncontrada;
  bool _cargando = false;
  bool _ocultarPass = true;

  @override
  void dispose() {
    _correoCtrl.dispose();
    _respuestaCtrl.dispose();
    _nuevaPassCtrl.dispose();
    _confirmarPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar contraseña')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Icon(
                        Icons.lock_reset_rounded,
                        size: 40,
                        color: esquema.primary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _preguntaEncontrada == null
                            ? 'Paso 1: Identifica tu cuenta'
                            : 'Paso 2: Verifica y crea una nueva contraseña',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _correoCtrl,
                        enabled: !_cargando && _preguntaEncontrada == null,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Correo electrónico registrado',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (String? v) =>
                            ValidadoresAuth.esCorreoValido(v ?? '')
                                ? null
                                : 'Ingresa un correo electrónico válido',
                      ),
                      if (_preguntaEncontrada == null) ...<Widget>[
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _cargando ? null : _buscarCuenta,
                          icon: _cargando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.search_rounded),
                          label: const Text('Continuar'),
                        ),
                      ] else ...<Widget>[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: esquema.primaryContainer.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Pregunta de seguridad',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _preguntaEncontrada!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _respuestaCtrl,
                          enabled: !_cargando,
                          decoration: const InputDecoration(
                            labelText: 'Tu respuesta de seguridad',
                            prefixIcon: Icon(Icons.key_outlined),
                          ),
                          validator: (String? v) =>
                              (v == null || v.trim().isEmpty)
                                  ? 'Captura tu respuesta de seguridad'
                                  : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _nuevaPassCtrl,
                          enabled: !_cargando,
                          obscureText: _ocultarPass,
                          decoration: InputDecoration(
                            labelText: 'Nueva contraseña',
                            hintText: 'Mín. 8 caracteres, 1 mayúscula y 1 número',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _ocultarPass
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _ocultarPass = !_ocultarPass),
                            ),
                          ),
                          validator: ValidadoresAuth.validarContrasenaFuerte,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _confirmarPassCtrl,
                          enabled: !_cargando,
                          obscureText: _ocultarPass,
                          decoration: const InputDecoration(
                            labelText: 'Confirmar nueva contraseña',
                            prefixIcon: Icon(Icons.check_circle_outline_rounded),
                          ),
                          validator: (String? v) => v != _nuevaPassCtrl.text
                              ? 'Las contraseñas no coinciden'
                              : null,
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: _cargando ? null : _restablecer,
                          icon: _cargando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.verified_user_outlined),
                          label: const Text('Restablecer contraseña'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _cargando
                              ? null
                              : () => setState(() {
                                    _preguntaEncontrada = null;
                                    _respuestaCtrl.clear();
                                    _nuevaPassCtrl.clear();
                                    _confirmarPassCtrl.clear();
                                  }),
                          child: const Text('Usar otro correo'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _buscarCuenta() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _cargando = true);
    try {
      final String pregunta = await ref
          .read(sesionAuthProvider.notifier)
          .consultarPreguntaSeguridad(_correoCtrl.text.trim());
      if (mounted) {
        setState(() => _preguntaEncontrada = pregunta);
      }
    } on Failure catch (f) {
      if (mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }

  Future<void> _restablecer() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _cargando = true);
    try {
      await ref.read(sesionAuthProvider.notifier).recuperarContrasena(
            correo: _correoCtrl.text.trim(),
            respuestaSeguridad: _respuestaCtrl.text.trim(),
            nuevaContrasena: _nuevaPassCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Contraseña restablecida con éxito. Ya puedes iniciar sesión.',
              ),
            ),
          );
        Navigator.of(context).pop();
      }
    } on Failure catch (f) {
      if (mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
      }
    }
  }
}
