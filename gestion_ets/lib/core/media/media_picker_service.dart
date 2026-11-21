import 'dart:io';

import 'package:flutter/services.dart';

import '../error/failures.dart';

/// Fuente de hardware para adquirir una fotografía (avatar o comprobante ETS).
enum OrigenImagen { camara, galeria }

/// Contrato para integración con cámara y galería del dispositivo (RF3).
abstract interface class MediaPickerService {
  /// Captura una fotografía con la cámara o selecciona una desde la galería,
  /// devolviendo la ruta local persistente optimizada o `null` si se canceló.
  Future<String?> seleccionarImagen(
    OrigenImagen origen, {
    String subcarpeta = 'general',
  });

  /// Elimina de forma segura un archivo local previamente guardado.
  Future<void> eliminarArchivoLocal(String ruta);
}

/// Implementación nativa Android mediante `MethodChannel` (`MainActivity.kt`),
/// usando `ACTION_IMAGE_CAPTURE` + `FileProvider` para cámara y Android Photo
/// Picker / SAF para galería sin requerir permisos amplios de almacenamiento.
class NativeMediaPickerService implements MediaPickerService {
  const NativeMediaPickerService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel(_nombreCanal);

  static const String _nombreCanal = 'com.example.gestion_ets/media_picker';

  final MethodChannel _canal;

  @override
  Future<String?> seleccionarImagen(
    OrigenImagen origen, {
    String subcarpeta = 'general',
  }) async {
    final String metodo =
        origen == OrigenImagen.camara ? 'pickFromCamera' : 'pickFromGallery';
    try {
      return await _canal.invokeMethod<String>(
        metodo,
        <String, String>{'subfolder': subcarpeta},
      );
    } on MissingPluginException {
      throw const ServerFailure(
        'La selección de imágenes solo está disponible en el dispositivo móvil',
      );
    } on PlatformException catch (error) {
      throw ServerFailure(
        error.message ?? 'No fue posible obtener la imagen del dispositivo',
      );
    }
  }

  @override
  Future<void> eliminarArchivoLocal(String ruta) async {
    if (ruta.trim().isEmpty) {
      return;
    }
    try {
      final File archivo = File(ruta);
      if (await archivo.exists()) {
        await archivo.delete();
      }
    } on Exception {
      // Si el archivo ya no existe o no puede borrarse, no bloquea el flujo.
    }
  }
}
