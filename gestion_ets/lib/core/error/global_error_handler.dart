import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Manejador global de excepciones (RNF2 — Confiabilidad): captura errores de
/// framework Flutter, errores asíncronos no controlados de la plataforma y
/// reemplaza la pantalla roja por una vista amigable para evitar cierres
/// inesperados (*crash*) durante el uso en vivo.
abstract final class GlobalErrorHandler {
  static bool _instalado = false;

  static void instalar() {
    if (_instalado) {
      return;
    }
    _instalado = true;

    FlutterError.onError = (FlutterErrorDetails detalles) {
      if (kDebugMode) {
        FlutterError.presentError(detalles);
      } else {
        debugPrint(
          '[FlutterError] ${detalles.exceptionAsString()}\n${detalles.stack}',
        );
      }
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace trazado) {
      debugPrint('[PlatformError] $error\n$trazado');
      return true;
    };

    ErrorWidget.builder = (FlutterErrorDetails detalles) {
      return Material(
        color: const Color(0xFFF3F8FC),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0x33006699)),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.error_outline_rounded,
                    size: 40,
                    color: Color(0xFF006699),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Ocurrió un inconveniente al mostrar esta sección',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF00446B),
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Regresa a la pantalla anterior o vuelve a intentarlo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    };
  }
}
