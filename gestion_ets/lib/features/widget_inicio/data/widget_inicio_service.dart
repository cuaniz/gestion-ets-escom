import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

import '../domain/proximos_ets_widget.dart';

/// Manda los próximos ETS al widget de pantalla de inicio.
abstract interface class WidgetInicioService {
  Future<void> actualizar(List<EtsParaWidget> proximos);
}

/// Implementación con el paquete `home_widget`: guarda el JSON en el
/// almacenamiento que lee el widget nativo y le pide que se vuelva a dibujar.
class HomeWidgetInicioService implements WidgetInicioService {
  const HomeWidgetInicioService();

  /// Nombre de la clase Kotlin del widget (`ProximoEtsWidget.kt`).
  static const String nombreAndroid = 'ProximoEtsWidget';

  @override
  Future<void> actualizar(List<EtsParaWidget> proximos) async {
    try {
      await HomeWidget.saveWidgetData<String>(
        claveProximosEtsWidget,
        jsonProximosEtsWidget(proximos),
      );
      await HomeWidget.updateWidget(androidName: nombreAndroid);
    } on PlatformException {
      // Sin widget agregado o fuera de Android: no pasa nada.
    } on MissingPluginException {
      // En pruebas o plataformas sin el plugin.
    }
  }
}
