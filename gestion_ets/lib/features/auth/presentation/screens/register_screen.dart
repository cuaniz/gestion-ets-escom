import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../routing/app_router.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../domain/entities/usuario.dart';
import '../../domain/usecases/registrar_usuario_usecase.dart';
import '../providers/auth_provider.dart';

/// Pantalla de **Registro de Usuarios (RF1)** con validación en tiempo real,
/// medidor de fortaleza de contraseña, selección de rol y pregunta de
/// seguridad para recuperación de contraseña olvidada.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, this.preferirRolAdmin = false});

  final bool preferirRolAdmin;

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

  late RolUsuario _rol;
  String _preguntaSeguridad = AppConstants.preguntasSeguridad.first;
  bool _ocultarPass = true;
  bool _ocultarConfirmar = true;

  @override
  void initState() {
    super.initState();
    _rol = widget.preferirRolAdmin
        ? RolUsuario.administrador
        : RolUsuario.estudiante;
  }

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
    final AsyncValue<Usuario?> sesion = ref.watch(sesionAuthProvider);
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final int fortaleza = ValidadoresAuth.fortalezaContrasena(_passCtrl.text);
    // El rol Administrador solo se ofrece si aún no hay cuentas en el equipo.
    final bool permitirAdmin =
        !(ref.watch(existenUsuariosProvider).valueOrNull ?? true);

    ref.listen<AsyncValue<Usuario?>>(sesionAuthProvider, (
      AsyncValue<Usuario?>? anterior,
      AsyncValue<Usuario?> actual,
    ) {
      if (actual.hasValue &&
          actual.value != null &&
          anterior?.valueOrNull?.id != actual.value!.id) {
        final Usuario usuario = actual.value!;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Cuenta creada y sesión JWT iniciada (${usuario.rol.etiqueta}).',
              ),
            ),
          );
        if (usuario.rol.esAdministrativo && widget.preferirRolAdmin) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            RutasApp.panel,
            ModalRoute.withName(RutasApp.inicio),
          );
        } else {
          Navigator.of(context).popUntil(
            (Route<dynamic> r) =>
                r.settings.name == RutasApp.inicio || r.isFirst,
          );
        }
      }
      final Object? error = actual.error;
      if (error != null && error is Failure && !actual.isLoading) {
        mostrarErrorEnSnackbar(context, error);
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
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
                        'Registro de cuenta ESCOM · IPN',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tu contraseña se protege con SHA-256 + sal aleatoria y '
                        'tu sesión se resguarda con JWT en Android Keystore.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: esquema.onSurfaceVariant,
                            ),
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _nombreCtrl,
                        enabled: !sesion.isLoading,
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
                        enabled: !sesion.isLoading,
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
                      TextFormField(
                        controller: _boletaCtrl,
                        enabled: !sesion.isLoading,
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
                      const SizedBox(height: 8),
                      if (permitirAdmin) ...<Widget>[
                        Text(
                          'Tipo de cuenta',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: esquema.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 6),
                        SegmentedButton<RolUsuario>(
                          segments: const <ButtonSegment<RolUsuario>>[
                            ButtonSegment<RolUsuario>(
                              value: RolUsuario.estudiante,
                              icon: Icon(Icons.school_outlined),
                              label: Text('Estudiante'),
                            ),
                            ButtonSegment<RolUsuario>(
                              value: RolUsuario.administrador,
                              icon: Icon(Icons.admin_panel_settings_outlined),
                              label: Text('Administrador'),
                            ),
                          ],
                          selected: <RolUsuario>{_rol},
                          onSelectionChanged: sesion.isLoading
                              ? null
                              : (Set<RolUsuario> sel) =>
                                  setState(() => _rol = sel.first),
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passCtrl,
                        enabled: !sesion.isLoading,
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
                        enabled: !sesion.isLoading,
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
                        onChanged: sesion.isLoading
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
                        enabled: !sesion.isLoading,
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
                        onPressed: sesion.isLoading ? null : _registrar,
                        icon: sesion.isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.person_add_rounded),
                        label: Text(
                          sesion.isLoading ? 'Creando cuenta…' : 'Registrarme',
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

  void _registrar() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final bool permitirAdmin =
        !(ref.read(existenUsuariosProvider).valueOrNull ?? true);
    ref.read(sesionAuthProvider.notifier).registrarUsuario(
          nombreCompleto: _nombreCtrl.text.trim(),
          correo: _correoCtrl.text.trim(),
          contrasena: _passCtrl.text,
          boleta: _boletaCtrl.text.trim(),
          rol: permitirAdmin ? _rol : RolUsuario.estudiante,
          preguntaSeguridad: _preguntaSeguridad,
          respuestaSeguridad: _respuestaCtrl.text.trim(),
        );
  }
}
