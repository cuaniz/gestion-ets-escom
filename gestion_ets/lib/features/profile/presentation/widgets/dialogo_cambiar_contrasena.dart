import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../auth/domain/usecases/registrar_usuario_usecase.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

/// Diálogo para cambiar la contraseña de la cuenta: pide la actual y valida
/// que la nueva cumpla las reglas de contraseña fuerte.
class DialogoCambiarContrasena extends ConsumerStatefulWidget {
  const DialogoCambiarContrasena({super.key});

  @override
  ConsumerState<DialogoCambiarContrasena> createState() =>
      _EstadoDialogoCambiarContrasena();
}

class _EstadoDialogoCambiarContrasena
    extends ConsumerState<DialogoCambiarContrasena> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _actualCtrl = TextEditingController();
  final TextEditingController _nuevaCtrl = TextEditingController();
  final TextEditingController _confirmarCtrl = TextEditingController();
  bool _guardando = false;

  @override
  void dispose() {
    _actualCtrl.dispose();
    _nuevaCtrl.dispose();
    _confirmarCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cambiar contraseña'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                controller: _actualCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Contraseña actual',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                ),
                validator: (String? v) =>
                    (v == null || v.isEmpty) ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nuevaCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nueva contraseña',
                  hintText: 'Mín. 8 caracteres, 1 mayúscula y 1 número',
                  prefixIcon: Icon(Icons.lock_reset_rounded),
                ),
                validator: ValidadoresAuth.validarContrasenaFuerte,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmarCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirmar nueva contraseña',
                  prefixIcon: Icon(Icons.check_circle_outline_rounded),
                ),
                validator: (String? v) => v != _nuevaCtrl.text
                    ? 'Las contraseñas no coinciden'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: const Text('Actualizar'),
        ),
      ],
    );
  }

  Future<void> _guardar() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _guardando = true);
    try {
      await ref.read(sesionAuthProvider.notifier).cambiarContrasena(
            contrasenaActual: _actualCtrl.text,
            nuevaContrasena: _nuevaCtrl.text,
          );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
                content: Text('Contraseña actualizada correctamente')),
          );
      }
    } on Failure catch (f) {
      if (mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }
}
