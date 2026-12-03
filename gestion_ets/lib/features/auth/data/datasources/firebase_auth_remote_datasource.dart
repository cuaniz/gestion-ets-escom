import 'dart:async' as async;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/usuario.dart';
import '../models/usuario_model.dart';
import 'auth_remote_datasource.dart';

/// Colección de Firestore con el perfil y el **rol** de cada cuenta
/// (`usuarios/{uid}`). Las reglas de `firestore.rules` impiden que una
/// cuenta cambie su propio rol: solo un administrador puede hacerlo.
const String coleccionUsuarios = 'usuarios';

/// Autenticación en la nube con **Firebase Authentication** (correo y
/// contraseña) y el perfil/rol en **Firestore**.
class FirebaseAuthRemoteDataSource implements AuthRemoteDataSource {
  FirebaseAuthRemoteDataSource({
    FirebaseAuth Function()? auth,
    FirebaseFirestore Function()? firestore,
  })  : _auth = auth ?? (() => FirebaseAuth.instance),
        _firestore = firestore ?? (() => FirebaseFirestore.instance);

  // Se obtienen al usarse: si Firebase no se pudo inicializar, el error se
  // traduce a "sin conexión" y la app sigue con la cuenta local.
  final FirebaseAuth Function() _auth;
  final FirebaseFirestore Function() _firestore;

  static const Duration _limite = Duration(seconds: 15);

  @override
  Future<AuthRemoteResponse> iniciarSesion({
    required String correo,
    required String contrasena,
  }) {
    return _ejecutar(() async {
      final UserCredential credencial = await _auth()
          .signInWithEmailAndPassword(email: correo, password: contrasena);
      final User usuario = credencial.user!;
      return AuthRemoteResponse(
        usuario: await _leerOCrearPerfil(
          usuario,
          nombreCompleto: usuario.displayName ?? '',
        ),
      );
    });
  }

  @override
  Future<AuthRemoteResponse> registrarUsuario({
    required String nombreCompleto,
    required String correo,
    required String contrasena,
    String boleta = '',
  }) {
    return _ejecutar(() async {
      final UserCredential credencial = await _auth()
          .createUserWithEmailAndPassword(email: correo, password: contrasena);
      final User usuario = credencial.user!;
      await usuario.updateDisplayName(nombreCompleto);
      return AuthRemoteResponse(
        usuario: await _leerOCrearPerfil(
          usuario,
          nombreCompleto: nombreCompleto,
          boleta: boleta,
        ),
      );
    });
  }

  @override
  Future<void> enviarCorreoRecuperacion(String correo) {
    return _ejecutar(() async {
      final FirebaseAuth auth = _auth();
      await auth.setLanguageCode('es');
      await auth.sendPasswordResetEmail(email: correo);
    });
  }

  @override
  Future<bool> actualizarPerfil({
    required String nombreCompleto,
    required String correo,
    String boleta = '',
  }) {
    return _ejecutar(() async {
      final User usuario = _usuarioActual();
      await _firestore()
          .collection(coleccionUsuarios)
          .doc(usuario.uid)
          .update(<String, Object>{
        'nombreCompleto': nombreCompleto,
        'boleta': boleta,
        'actualizadoEn': FieldValue.serverTimestamp(),
      });
      await usuario.updateDisplayName(nombreCompleto);
      final bool cambiaCorreo =
          correo.trim().toLowerCase() != (usuario.email ?? '').toLowerCase();
      if (cambiaCorreo) {
        await _auth().setLanguageCode('es');
        await usuario.verifyBeforeUpdateEmail(correo.trim());
      }
      return cambiaCorreo;
    });
  }

  @override
  Future<void> cambiarContrasena({
    required String contrasenaActual,
    required String nuevaContrasena,
  }) {
    return _ejecutar(() async {
      final User usuario = _usuarioActual();
      await usuario.reauthenticateWithCredential(
        EmailAuthProvider.credential(
          email: usuario.email ?? '',
          password: contrasenaActual,
        ),
      );
      await usuario.updatePassword(nuevaContrasena);
    });
  }

  @override
  Future<void> cerrarSesion() => _ejecutar(() => _auth().signOut());

  /// Sin sesión en la nube (p. ej. se inició sesión sin internet) los cambios
  /// se guardan solo en el teléfono, igual que sin conexión.
  User _usuarioActual() {
    final User? usuario = _auth().currentUser;
    if (usuario == null) {
      throw const NoConnectionException(
        'No hay una sesión en la nube; el cambio se guarda en este teléfono',
      );
    }
    return usuario;
  }

  /// Lee `usuarios/{uid}`; si no existe (cuenta recién creada o creada desde
  /// la consola) lo crea con rol de estudiante.
  Future<UsuarioModel> _leerOCrearPerfil(
    User usuario, {
    String nombreCompleto = '',
    String boleta = '',
  }) async {
    final DocumentReference<Map<String, dynamic>> referencia =
        _firestore().collection(coleccionUsuarios).doc(usuario.uid);
    final DocumentSnapshot<Map<String, dynamic>> documento =
        await referencia.get();
    final String correo = (usuario.email ?? '').toLowerCase();

    Map<String, dynamic> datos;
    if (documento.exists) {
      datos = documento.data()!;
      // El correo se confirma en Firebase Auth; Firestore se pone al día.
      if (datos['correo'] != correo) {
        await referencia.update(<String, Object>{
          'correo': correo,
          'actualizadoEn': FieldValue.serverTimestamp(),
        });
      }
    } else {
      datos = <String, dynamic>{
        'nombreCompleto': nombreCompleto,
        'correo': correo,
        'boleta': boleta,
        'rol': RolUsuario.estudiante.name,
        'creadoEn': FieldValue.serverTimestamp(),
      };
      await referencia.set(datos);
    }

    return UsuarioModel(
      id: usuario.uid,
      uidNube: usuario.uid,
      correo: correo,
      nombreUsuario: correo.split('@').first,
      nombreCompleto: (datos['nombreCompleto'] as String?)?.trim().isNotEmpty ==
              true
          ? datos['nombreCompleto'] as String
          : nombreCompleto,
      boleta: datos['boleta'] as String? ?? boleta,
      rol: RolUsuario.values.firstWhere(
        (RolUsuario r) => r.name == datos['rol'],
        orElse: () => RolUsuario.estudiante,
      ),
      contrasenaEncriptada: '',
    );
  }

  Future<T> _ejecutar<T>(Future<T> Function() accion) async {
    try {
      return await accion().timeout(_limite);
    } on FirebaseException catch (error) {
      // Incluye FirebaseAuthException.
      throw traducirErrorFirebase(error.code);
    } on async.TimeoutException {
      throw const TimeoutException();
    }
  }
}

/// Traduce los códigos de error de Firebase (Auth, Firestore y Core) a las
/// excepciones de la capa de datos, con mensajes en español.
Exception traducirErrorFirebase(String codigo) {
  switch (codigo) {
    case 'network-request-failed':
    case 'unavailable':
    case 'deadline-exceeded':
    case 'no-app':
    case 'core/no-app':
      return const NoConnectionException();
    case 'invalid-credential':
    case 'invalid-login-credentials':
    case 'wrong-password':
    case 'user-not-found':
    case 'invalid-email':
      return const CredencialesInvalidasException(
        'Correo/usuario o contraseña incorrectos',
      );
    case 'user-disabled':
      return const CredencialesInvalidasException(
        'Esta cuenta está deshabilitada',
      );
    case 'requires-recent-login':
      return const CredencialesInvalidasException(
        'Por seguridad, cierra sesión y vuelve a entrar antes de este cambio',
      );
    case 'email-already-in-use':
    case 'credential-already-in-use':
      return const CorreoEnUsoException();
    case 'weak-password':
      return const ServerException(
        'La contraseña es demasiado débil (mínimo 6 caracteres)',
      );
    case 'too-many-requests':
      return const ServerException(
        'Demasiados intentos. Espera unos minutos y vuelve a intentarlo',
      );
    case 'operation-not-allowed':
      return const ServerException(
        'El acceso con correo y contraseña no está activado en Firebase',
      );
    case 'permission-denied':
      return const ServerException('No tienes permiso para esta acción');
    default:
      return const ServerException(
        'No fue posible completar la operación en la nube',
      );
  }
}
