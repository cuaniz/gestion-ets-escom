import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../domain/usecases/registrar_usuario_usecase.dart';
import '../providers/auth_provider.dart';

/// Pantalla de **Registro de Usuarios (RF1)** con validación en tiempo real,
/// medidor de fortaleza de contraseña y pregunta de
/// seguridad para recuperación de contraseña olvidada.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.prepararDemo = false});

  final bool prepararDemo;

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nombreCtrl = TextEditingController();
  final TextEditingController _correoCtrl = TextEditingController();
  final TextEditingController _boletaCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _confirmarPassCtrl = TextEditingController();
  final TextEditingController _respuestaCtrl = TextEditingController();

  bool _guardandoDemo = false;
  String _preguntaSeguridad = AppConstants.preguntasSeguridad.first;
  bool _ocultarPass = true;
  bool _ocultarConfirmar = true;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _correoCtrl.dispose();
    _boletaCtrl.dispose();
    _passCtrl.dispose();
    _confirmarPassCtrl.dispose();
    _respuestaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool cargando =
        _guardandoDemo || ref.watch(sesionAuthProvider).isLoading;
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final int fortaleza = ValidadoresAuth.fortalezaContrasena(_passCtrl.text);

    return Scaffold(
      appBar: AppBar(
        title: Text(
            widget.prepararDemo ? 'Administrador de demo' : 'Crear cuenta'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        widget.prepararDemo
                            ? 'Cuenta administrativa local'
                            : 'Cuenta de estudiante',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.prepararDemo
                            ? 'Elige las credenciales que usarás en la demostración.'
                            : 'Regístrate para guardar tu agenda y el seguimiento de tus ETS.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: esquema.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _nombreCtrl,
                        enabled: !cargando,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Nombre completo',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (String? v) =>
                            (v == null || v.trim().length < 3)
                                ? 'Ingresa tu nombre completo (mín. 3 letras)'
                                : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _correoCtrl,
                        enabled: !cargando,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Correo electrónico',
                          hintText: 'ejemplo@alumno.ipn.mx',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (String? v) =>
                            ValidadoresAuth.esCorreoValido(v ?? '')
                                ? null
                                : 'Ingresa un correo electrónico válido',
                      ),
                      const SizedBox(height: 14),
                      if (!widget.prepararDemo)
                        TextFormField(
                          controller: _boletaCtrl,
                          enabled: !cargando,
                          keyboardType: TextInputType.number,
                          maxLength: 10,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Número de boleta IPN (opcional)',
                            hintText: '10 dígitos, ej. 2023630123',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                          validator: (String? v) =>
                              CalculadoraEts.esBoletaValida(v ?? '')
                                  ? null
                                  : 'La boleta IPN debe tener 10 dígitos',
                        ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passCtrl,
                        enabled: !cargando,
                        obscureText: _ocultarPass,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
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
                      if (_passCtrl.text.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 8),
                        _barraFortaleza(context, fortaleza),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _confirmarPassCtrl,
                        enabled: !cargando,
                        obscureText: _ocultarConfirmar,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Confirmar contraseña',
                          prefixIcon: const Icon(Icons.lock_reset_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _ocultarConfirmar
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () => setState(
                              () => _ocultarConfirmar = !_ocultarConfirmar,
                            ),
                          ),
                        ),
                        validator: (String? v) => v != _passCtrl.text
                            ? 'Las contraseñas no coinciden'
                            : null,
                      ),
                      const Divider(height: 28),
                      Text(
                        'Recuperación de cuenta',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _preguntaSeguridad,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Pregunta de seguridad',
                          prefixIcon: Icon(Icons.help_outline_rounded),
                        ),
                        items: AppConstants.preguntasSeguridad
                            .map(
                              (String p) => DropdownMenuItem<String>(
                                value: p,
                                child: Text(p, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: cargando
                            ? null
                            : (String? valor) {
                                if (valor != null) {
                                  setState(() => _preguntaSeguridad = valor);
                                }
                              },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _respuestaCtrl,
                        enabled: !cargando,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _registrar(),
                        decoration: const InputDecoration(
                          labelText: 'Respuesta de seguridad',
                          hintText: 'Se guarda encriptada (no distingue mayúsculas)',
                          prefixIcon: Icon(Icons.key_outlined),
                        ),
                        validator: (String? v) =>
                            (v == null || v.trim().length < 2)
                                ? 'Captura una respuesta (mínimo 2 caracteres)'
                                : null,
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: cargando ? null : _registrar,
                        icon: cargando
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.person_add_rounded),
                        label: Text(
                          cargando ? 'Creando cuenta…' : 'Registrarme',
                        ),
                      ),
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

  Widget _barraFortaleza(BuildContext context, int nivel) {
    final Color color = switch (nivel) {
      <= 1 => Theme.of(context).colorScheme.error,
      2 => Colors.orange.shade700,
      _ => Colors.green.shade700,
    };
    final String etiqueta = switch (nivel) {
      <= 1 => 'Seguridad débil',
      2 => 'Seguridad media',
      _ => 'Seguridad fuerte',
    };
    return Row(
      children: <Widget>[
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: nivel / 3,
              minHeight: 6,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          etiqueta,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }

  Future<void> _registrar() async {
    if (_guardandoDemo ||
        ref.read(sesionAuthProvider).isLoading ||
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final SesionAuth sesion = ref.read(sesionAuthProvider.notifier);
    final String nombre = _nombreCtrl.text.trim();
    final String correo = _correoCtrl.text.trim();
    final String contrasena = _passCtrl.text;
    final String respuesta = _respuestaCtrl.text.trim();

    if (widget.prepararDemo) {
      setState(() => _guardandoDemo = true);
      try {
        await sesion.prepararAdministradorDemo(
          nombreCompleto: nombre,
          correo: correo,
          contrasena: contrasena,
          preguntaSeguridad: _preguntaSeguridad,
          respuestaSeguridad: respuesta,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Administrador creado. Ya puedes iniciar sesión.')),
          );
          Navigator.of(context).pop();
        }
      } on Failure catch (error) {
        if (mounted) mostrarErrorEnSnackbar(context, error);
      } finally {
        if (mounted) setState(() => _guardandoDemo = false);
      }
      return;
    }

    await sesion.registrarUsuario(
      nombreCompleto: nombre,
      correo: correo,
      contrasena: contrasena,
      boleta: _boletaCtrl.text.trim(),
      preguntaSeguridad: _preguntaSeguridad,
      respuestaSeguridad: respuesta,
    );
    if (!mounted) return;
    if (ref.read(sesionAuthProvider).error case final Failure error) {
      mostrarErrorEnSnackbar(context, error);
    }
  }
}
