import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/media/media_picker_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/marca_ipn.dart';
import '../../../../routing/app_router.dart';
import '../../../auth/domain/entities/usuario.dart';
import '../../../auth/domain/usecases/registrar_usuario_usecase.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../ets_process/domain/entities/ets_proceso_models.dart';
import '../../../ets_process/domain/services/calculadora_ets.dart';
import '../../../ets_process/presentation/providers/ets_proceso_provider.dart';
import 'configuracion_screen.dart';

/// Pantalla de **Gestión de Perfil y Avatar (RF1 + RF3)**:
/// - Visualiza y edita datos personales (nombre, correo, boleta IPN).
/// - Permite capturar o elegir una **fotografía de avatar** con cámara/galería.
/// - Reúne las opciones de la cuenta: **Configuración** (tema, recordatorios y
///   seguridad, en [ConfiguracionScreen]), cambio de contraseña, panel
///   administrativo (solo roles administrativos) y cierre de sesión seguro.
class PerfilScreen extends ConsumerStatefulWidget {
  const PerfilScreen({super.key});

  @override
  ConsumerState<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends ConsumerState<PerfilScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nombreCtrl = TextEditingController();
  final TextEditingController _correoCtrl = TextEditingController();
  final TextEditingController _boletaCtrl = TextEditingController();

  String _ultimaClaveSincronizada = '';
  bool _guardando = false;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _correoCtrl.dispose();
    _boletaCtrl.dispose();
    super.dispose();
  }

  void _sincronizarCampos(Usuario? usuario, PerfilAlumnoEts perfilLocal) {
    final String clave =
        '${usuario?.id ?? 'invitado'}|${usuario?.nombreCompleto ?? perfilLocal.nombre}|'
        '${usuario?.correo ?? ''}|${usuario?.boleta ?? perfilLocal.boleta}';
    if (clave == _ultimaClaveSincronizada) {
      return;
    }
    _ultimaClaveSincronizada = clave;
    _nombreCtrl.text = usuario != null
        ? usuario.nombreCompleto
        : perfilLocal.nombre;
    _correoCtrl.text = usuario?.correo ?? '';
    _boletaCtrl.text = usuario != null && usuario.boleta.isNotEmpty
        ? usuario.boleta
        : perfilLocal.boleta;
  }

  @override
  Widget build(BuildContext context) {
    final Usuario? usuario = ref.watch(sesionAuthProvider).valueOrNull;
    final PerfilAlumnoEts perfilLocal = ref.watch(perfilAlumnoProvider);

    _sincronizarCampos(usuario, perfilLocal);

    final String avatarPath = (usuario != null && usuario.avatarPath.isNotEmpty)
        ? usuario.avatarPath
        : perfilLocal.avatarPath;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: <Widget>[
            InsigniaEscom(altura: 30),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('Mi Perfil'),
                  Text(
                    'Cuenta y datos personales',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xD9FFFFFF),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Configuración',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _abrirConfiguracion(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: <Widget>[
          _tarjetaEncabezadoCuenta(context, usuario, perfilLocal, avatarPath),
          const SizedBox(height: 16),
          _tarjetaDatosPersonales(context, usuario, perfilLocal, avatarPath),
          const SizedBox(height: 16),
          _tarjetaOpciones(context, usuario),
        ],
      ),
    );
  }

  Widget _tarjetaEncabezadoCuenta(
    BuildContext context,
    Usuario? usuario,
    PerfilAlumnoEts perfilLocal,
    String avatarPath,
  ) {
    final bool tieneAvatar =
        avatarPath.isNotEmpty && File(avatarPath).existsSync();
    final String titulo = usuario != null
        ? usuario.nombreCompleto
        : (perfilLocal.nombre.isNotEmpty
            ? perfilLocal.nombre
            : 'Modo invitado (local)');
    final String subtitulo = usuario != null
        ? '${usuario.identificadorVisible} · ${usuario.rol.etiqueta}'
        : 'Inicia sesión para respaldar tu cuenta y tus ETS';

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(gradient: AppTheme.gradienteEscom),
            child: Row(
              children: <Widget>[
                Stack(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      backgroundImage:
                          tieneAvatar ? FileImage(File(avatarPath)) : null,
                      child: tieneAvatar
                          ? null
                          : const Icon(
                              Icons.person_rounded,
                              size: 38,
                              color: Colors.white,
                            ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _mostrarOpcionesAvatar(
                            context,
                            usuario,
                            perfilLocal,
                            avatarPath,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(
                              Icons.camera_alt_rounded,
                              size: 16,
                              color: AppTheme.azulEscom,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        titulo,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitulo,
                        style: const TextStyle(
                          color: Color(0xE6FFFFFF),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: usuario == null
                ? Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: () =>
                            Navigator.of(context).pushNamed(RutasApp.login),
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Iniciar sesión'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).pushNamed(
                          RutasApp.registro,
                          arguments: false,
                        ),
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: const Text('Crear cuenta'),
                      ),
                    ],
                  )
                : Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: () => _mostrarOpcionesAvatar(
                          context,
                          usuario,
                          perfilLocal,
                          avatarPath,
                        ),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Cambiar avatar'),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaDatosPersonales(
    BuildContext context,
    Usuario? usuario,
    PerfilAlumnoEts perfilLocal,
    String avatarPath,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.badge_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Datos personales',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nombreCtrl,
                enabled: !_guardando,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (String? v) {
                  if (usuario != null && (v == null || v.trim().length < 3)) {
                    return 'Captura tu nombre completo (mín. 3 letras)';
                  }
                  return null;
                },
              ),
              if (usuario != null) ...<Widget>[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _correoCtrl,
                  enabled: !_guardando,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (String? v) =>
                      ValidadoresAuth.esCorreoValido(v ?? '')
                          ? null
                          : 'Ingresa un correo electrónico válido',
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _boletaCtrl,
                enabled: !_guardando,
                keyboardType: TextInputType.number,
                maxLength: 10,
                decoration: const InputDecoration(
                  labelText: 'Número de boleta IPN (10 dígitos)',
                  hintText: 'Ej. 2023630123',
                  prefixIcon: Icon(Icons.confirmation_number_outlined),
                ),
                validator: (String? v) => CalculadoraEts.esBoletaValida(v ?? '')
                    ? null
                    : 'La boleta IPN debe tener 10 dígitos',
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _guardando
                    ? null
                    : () => _guardarDatos(usuario, perfilLocal, avatarPath),
                icon: _guardando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: const Text('Guardar perfil'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opciones de la cuenta en forma de lista: lo que antes eran tarjetas de
  /// preferencias y seguridad ahora vive en [ConfiguracionScreen].
  Widget _tarjetaOpciones(BuildContext context, Usuario? usuario) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          if (usuario != null && usuario.rol.esAdministrativo) ...<Widget>[
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Panel administrativo'),
              subtitle: const Text('Exámenes, catálogos y convocatoria'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).pushNamed(RutasApp.panel),
            ),
            const Divider(height: 1),
          ],
          if (usuario == null) ...<Widget>[
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Acceso administrativo'),
              subtitle: const Text('Para personal de Gestión Escolar'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).pushNamed(RutasApp.acceso),
            ),
            const Divider(height: 1),
          ],
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Configuración'),
            subtitle: const Text('Tema, recordatorios y seguridad'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => _abrirConfiguracion(context),
          ),
          if (usuario != null) ...<Widget>[
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.password_rounded),
              title: const Text('Cambiar contraseña'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _abrirDialogoCambiarContrasena(context),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(Icons.logout_rounded, color: esquema.error),
              title: Text(
                'Cerrar sesión',
                style: TextStyle(color: esquema.error),
              ),
              onTap: () => _confirmarCerrarSesion(context),
            ),
          ],
        ],
      ),
    );
  }

  void _abrirConfiguracion(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ConfiguracionScreen()),
    );
  }

  Future<void> _mostrarOpcionesAvatar(
    BuildContext context,
    Usuario? usuario,
    PerfilAlumnoEts perfilLocal,
    String avatarActual,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto con la cámara'),
              onTap: () {
                Navigator.of(ctx).pop();
                _seleccionarAvatar(
                  OrigenImagen.camara,
                  usuario,
                  perfilLocal,
                  avatarActual,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir desde la galería'),
              onTap: () {
                Navigator.of(ctx).pop();
                _seleccionarAvatar(
                  OrigenImagen.galeria,
                  usuario,
                  perfilLocal,
                  avatarActual,
                );
              },
            ),
            if (avatarActual.isNotEmpty)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: const Text('Quitar fotografía de avatar'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _actualizarSoloAvatar('', usuario, perfilLocal, avatarActual);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _seleccionarAvatar(
    OrigenImagen origen,
    Usuario? usuario,
    PerfilAlumnoEts perfilLocal,
    String avatarAnterior,
  ) async {
    try {
      final String? ruta = await sl<MediaPickerService>().seleccionarImagen(
        origen,
        subcarpeta: 'avatars',
      );
      if (ruta == null || !mounted) {
        return;
      }
      await _actualizarSoloAvatar(ruta, usuario, perfilLocal, avatarAnterior);
    } on Failure catch (f) {
      if (mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }

  Future<void> _actualizarSoloAvatar(
    String nuevaRuta,
    Usuario? usuario,
    PerfilAlumnoEts perfilLocal,
    String avatarAnterior,
  ) async {
    try {
      if (usuario != null) {
        await ref.read(sesionAuthProvider.notifier).actualizarPerfil(
              nombreCompleto: usuario.nombreCompleto,
              correo: usuario.correo.isNotEmpty
                  ? usuario.correo
                  : '${usuario.nombreUsuario}@escom.ipn.mx',
              boleta: usuario.boleta,
              avatarPath: nuevaRuta,
            );
      }
      await ref.read(perfilAlumnoProvider.notifier).guardar(
            perfilLocal.copyWith(avatarPath: nuevaRuta),
          );
      if (avatarAnterior.isNotEmpty && avatarAnterior != nuevaRuta) {
        await sl<MediaPickerService>().eliminarArchivoLocal(avatarAnterior);
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(
                nuevaRuta.isEmpty
                    ? 'Fotografía de avatar eliminada'
                    : 'Fotografía de avatar actualizada',
              ),
            ),
          );
      }
    } on Failure catch (f) {
      if (mounted) {
        mostrarErrorEnSnackbar(context, f);
      }
    }
  }

  Future<void> _guardarDatos(
    Usuario? usuario,
    PerfilAlumnoEts perfilLocal,
    String avatarPath,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _guardando = true);
    try {
      final String nombre = _nombreCtrl.text.trim();
      final String boleta = _boletaCtrl.text.trim();
      if (usuario != null) {
        await ref.read(sesionAuthProvider.notifier).actualizarPerfil(
              nombreCompleto: nombre,
              correo: _correoCtrl.text.trim(),
              boleta: boleta,
              avatarPath: avatarPath,
            );
      }
      await ref.read(perfilAlumnoProvider.notifier).guardar(
            PerfilAlumnoEts(
              nombre: nombre,
              boleta: boleta,
              avatarPath: avatarPath,
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Datos del perfil guardados')),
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

  Future<void> _abrirDialogoCambiarContrasena(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _DialogoCambiarContrasena(),
    );
  }

  Future<void> _confirmarCerrarSesion(BuildContext context) async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text(
          'Se revocará tu token JWT de este dispositivo de forma segura.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmar ?? false) {
      await ref.read(sesionAuthProvider.notifier).cerrarSesion();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(content: Text('Sesión cerrada y token JWT revocado')),
          );
      }
    }
  }
}

class _DialogoCambiarContrasena extends ConsumerStatefulWidget {
  const _DialogoCambiarContrasena();

  @override
  ConsumerState<_DialogoCambiarContrasena> createState() =>
      _DialogoCambiarContrasenaState();
}

class _DialogoCambiarContrasenaState
    extends ConsumerState<_DialogoCambiarContrasena> {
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
            const SnackBar(content: Text('Contraseña actualizada correctamente')),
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
