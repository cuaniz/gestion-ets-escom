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

  Map<String, bool> leerChecklist(String cuentaId) {
    final Map<String, bool> base = <String, bool>{
      for (final PasoChecklistInfo paso in ChecklistOficialEts.pasos) paso.id: false,
    };
    final String? crudo =
        _prefs.getString('${AppConstants.prefChecklistEts}.$cuentaId');
    if (crudo == null || crudo.isEmpty) {
      return base;
    }
    try {
      final Map<String, dynamic> decodificado =
          jsonDecode(crudo) as Map<String, dynamic>;
      for (final MapEntry<String, dynamic> entry in decodificado.entries) {
        if (base.containsKey(entry.key) && entry.value is bool) {
          base[entry.key] = entry.value as bool;
        }
      }
      return base;
    } on FormatException {
      return base;
    }
  }

  Future<void> guardarChecklist(String cuentaId, Map<String, bool> estado) {
    return _prefs.setString(
        '${AppConstants.prefChecklistEts}.$cuentaId', jsonEncode(estado));
  }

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

  // --- Preferencia de anticipación del recordatorio ---

  int leerAnticipacionHoras() {
    final int? horas = _prefs.getInt(AppConstants.prefAnticipacionHoras);
    if (horas != null && AppConstants.opcionesAnticipacionHoras.contains(horas)) {
      return horas;
    }
    return AppConstants.anticipacionRecordatorio.inHours;
  }

  Future<void> guardarAnticipacionHoras(int horas) {
    return _prefs.setInt(AppConstants.prefAnticipacionHoras, horas);
  }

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

