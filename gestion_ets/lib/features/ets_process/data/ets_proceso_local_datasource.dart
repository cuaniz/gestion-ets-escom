import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../domain/entities/ets_proceso_models.dart';

/// Persistencia local en `SharedPreferences` para todo el flujo específico de
/// **ETS IPN / ESCOM**: convocatoria vigente, checklist de pasos, seguimiento
/// individual por ETS, perfil/boleta del alumno y preferencia de recordatorio.
class EtsProcesoLocalDataSource {
  const EtsProcesoLocalDataSource(this._prefs);

  final SharedPreferences _prefs;

  // --- Convocatoria ---

  ConvocatoriaEts leerConvocatoria() {
    final String? crudo = _prefs.getString(AppConstants.prefConvocatoriaEts);
    if (crudo == null || crudo.isEmpty) {
      return ConvocatoriaEts.porDefecto();
    }
    try {
      final Map<String, dynamic> mapa = jsonDecode(crudo) as Map<String, dynamic>;
      return ConvocatoriaEts.fromJson(mapa);
    } on FormatException {
      return ConvocatoriaEts.porDefecto();
    }
  }

  Future<void> guardarConvocatoria(ConvocatoriaEts convocatoria) {
    return _prefs.setString(
      AppConstants.prefConvocatoriaEts,
      jsonEncode(convocatoria.toJson()),
    );
  }

  Future<void> restablecerConvocatoria() {
    return _prefs.remove(AppConstants.prefConvocatoriaEts);
  }

  // --- Checklist del trámite ---

  /// Casillas palomeadas por la cuenta (pasos del trámite o, con
  /// [clave] = `prefChecklistDocumentos`, documentos). Las que faltan valen
  /// `false`; se aceptan ids nuevos porque la guía viene de la nube.
  Map<String, bool> leerChecklist(
    String cuentaId, {
    String clave = AppConstants.prefChecklistEts,
  }) {
    final String? crudo = _prefs.getString('$clave.$cuentaId');
    if (crudo == null || crudo.isEmpty) {
      return <String, bool>{};
    }
    try {
      final Map<String, dynamic> decodificado =
          jsonDecode(crudo) as Map<String, dynamic>;
      return <String, bool>{
        for (final MapEntry<String, dynamic> entry in decodificado.entries)
          if (entry.value is bool) entry.key: entry.value as bool,
      };
    } on FormatException {
      return <String, bool>{};
    }
  }

  Future<void> guardarChecklist(
    String cuentaId,
    Map<String, bool> estado, {
    String clave = AppConstants.prefChecklistEts,
  }) {
    return _prefs.setString('$clave.$cuentaId', jsonEncode(estado));
  }

  // --- Guía del trámite (copia de `contenido/guia`) ---

  /// Copia guardada de la guía; si no hay, la de por defecto con la
  /// convocatoria que se hubiera editado antes en este teléfono.
  GuiaTramite leerGuia() {
    final String? crudo = _prefs.getString(AppConstants.prefGuiaTramite);
    if (crudo != null && crudo.isNotEmpty) {
      try {
        return GuiaTramite.fromJson(jsonDecode(crudo) as Map<String, dynamic>);
      } on FormatException {
        // Copia dañada: se usa la de por defecto.
      }
    }
    return GuiaTramite.porDefecto().copyWith(convocatoria: leerConvocatoria());
  }

  Future<void> guardarGuia(GuiaTramite guia) =>
      _prefs.setString(AppConstants.prefGuiaTramite, jsonEncode(guia.toJson()));

  // --- Mis documentos y modo "día del examen" (F2.2) ---

  /// Rutas de las fotos de **Mis documentos** de la cuenta (tipo → ruta).
  /// Los tipos se guardan por su nombre (`DocumentoPersonal.name`).
  Map<String, String> leerMisDocumentos(String cuentaId) {
    final String? crudo =
        _prefs.getString('${AppConstants.prefMisDocumentos}.$cuentaId');
    if (crudo == null || crudo.isEmpty) {
      return <String, String>{};
    }
    try {
      final Object? datos = jsonDecode(crudo);
      return <String, String>{
        if (datos is Map)
          for (final MapEntry<Object?, Object?> e in datos.entries)
            if (e.value is String && (e.value! as String).isNotEmpty)
              e.key.toString(): e.value! as String,
      };
    } on FormatException {
      return <String, String>{};
    }
  }

  Future<void> guardarMisDocumentos(String cuentaId, Map<String, String> rutas) =>
      _prefs.setString(
        '${AppConstants.prefMisDocumentos}.$cuentaId',
        jsonEncode(rutas),
      );

  /// Último día (`AAAA-MM-DD`) en que se abrió sola la pantalla del día del
  /// examen para la cuenta.
  String? leerDiaExamenMostrado(String cuentaId) =>
      _prefs.getString('${AppConstants.prefDiaExamenMostrado}.$cuentaId');

  Future<void> guardarDiaExamenMostrado(String cuentaId, String dia) =>
      _prefs.setString('${AppConstants.prefDiaExamenMostrado}.$cuentaId', dia);

  // --- Seguimiento individual por examen ---

  Map<String, SeguimientoExamen> leerSeguimientos(String cuentaId) {
    final String? crudo =
        _prefs.getString('${AppConstants.prefSeguimientoEts}.$cuentaId');
    if (crudo == null || crudo.isEmpty) {
      return <String, SeguimientoExamen>{};
    }
    try {
      final Map<String, dynamic> decodificado =
          jsonDecode(crudo) as Map<String, dynamic>;
      final Map<String, SeguimientoExamen> mapa = <String, SeguimientoExamen>{};
      for (final MapEntry<String, dynamic> entry in decodificado.entries) {
        if (entry.value is Map<String, dynamic>) {
          mapa[entry.key] = SeguimientoExamen.fromJson(
            entry.value as Map<String, dynamic>,
          );
        }
      }
      return mapa;
    } on FormatException {
      return <String, SeguimientoExamen>{};
    }
  }

  Future<void> guardarSeguimientos(
      String cuentaId, Map<String, SeguimientoExamen> mapa) {
    final Map<String, dynamic> serializado = mapa.map(
      (String k, SeguimientoExamen v) => MapEntry<String, dynamic>(k, v.toJson()),
    );
    return _prefs.setString(
      '${AppConstants.prefSeguimientoEts}.$cuentaId',
      jsonEncode(serializado),
    );
  }

  // --- Perfil del alumno (Boleta y Nombre opcionales) ---

  PerfilAlumnoEts leerPerfilAlumno() {
    final String? crudo = _prefs.getString(AppConstants.prefPerfilAlumnoEts);
    if (crudo == null || crudo.isEmpty) {
      return const PerfilAlumnoEts();
    }
    try {
      final Map<String, dynamic> mapa = jsonDecode(crudo) as Map<String, dynamic>;
      return PerfilAlumnoEts.fromJson(mapa);
    } on FormatException {
      return const PerfilAlumnoEts();
    }
  }

  Future<void> guardarPerfilAlumno(PerfilAlumnoEts perfil) {
    return _prefs.setString(
      AppConstants.prefPerfilAlumnoEts,
      jsonEncode(perfil.toJson()),
    );
  }

  // --- Preferencia de anticipación de los recordatorios ---

  /// Con cuántas horas de anticipación se avisa de cada examen. Por defecto
  /// 1 día y 2 horas antes.
  Set<int> leerAnticipaciones() {
    final List<String>? guardadas =
        _prefs.getStringList(AppConstants.prefAnticipacionesHoras);
    final Set<int> horas = <int>{
      for (final String h in guardadas ?? const <String>[])
        if (AppConstants.opcionesAnticipacionHoras.contains(int.tryParse(h)))
          int.parse(h),
    };
    return horas.isEmpty ? AppConstants.anticipacionesPorDefectoHoras : horas;
  }

  Future<void> guardarAnticipaciones(Set<int> horas) => _prefs.setStringList(
        AppConstants.prefAnticipacionesHoras,
        <String>[for (final int h in horas) '$h'],
      );

  // --- Qué avisos recibir ---

  bool leerPreferencia(String clave) => _prefs.getBool(clave) ?? true;

  Future<void> guardarPreferencia(String clave, bool valor) =>
      _prefs.setBool(clave, valor);

  // --- Preferencias de la cuenta (Tema y notificaciones globales) ---

  ThemeMode leerModoTema() {
    final String? valor = _prefs.getString(AppConstants.prefModoTema);
    return switch (valor) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> guardarModoTema(ThemeMode modo) {
    final String texto = switch (modo) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    return _prefs.setString(AppConstants.prefModoTema, texto);
  }

  bool leerNotificacionesActivas() {
    return _prefs.getBool(AppConstants.prefNotificacionesActivas) ?? true;
  }

  Future<void> guardarNotificacionesActivas(bool activas) {
    return _prefs.setBool(AppConstants.prefNotificacionesActivas, activas);
  }
}

