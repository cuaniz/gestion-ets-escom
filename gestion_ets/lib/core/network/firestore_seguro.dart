import 'dart:async' as async;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/auth/data/datasources/firebase_auth_remote_datasource.dart'
    show traducirErrorFirebase;
import '../error/error_mapper.dart';
import '../error/exceptions.dart' as errores;

/// Tiempo máximo de espera de una operación con Firestore.
const Duration limiteFirestore = Duration(seconds: 20);

/// Ejecuta una operación con Firestore y convierte cualquier error en un
/// `Failure` con mensaje en español (sin conexión, sin permiso, etc.).
///
/// Lo usan los repositorios del panel de administración, que trabajan
/// siempre en línea.
Future<T> ejecutarEnFirestore<T>(Future<T> Function() operacion) async {
  try {
    return await operacion().timeout(limiteFirestore);
  } on FirebaseException catch (error) {
    throw mapearAFailure(traducirErrorFirebase(error.code));
  } on async.TimeoutException {
    throw mapearAFailure(const errores.TimeoutException());
  } on Exception catch (error) {
    throw mapearAFailure(error);
  }
}
