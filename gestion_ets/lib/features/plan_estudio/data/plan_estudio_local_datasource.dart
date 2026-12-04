import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/plan_estudio.dart';

/// Guarda en el teléfono los planes de estudio (por cuenta) y la
/// preferencia del recordatorio diario (por teléfono).
class PlanEstudioLocalDataSource {
  const PlanEstudioLocalDataSource(this._prefs);

  final SharedPreferences _prefs;

  static const String _clavePlanes = 'planes_estudio';
  static const String _claveActivo = 'recordatorio_estudio_activo';
  static const String _claveMinutos = 'recordatorio_estudio_minutos';
  static const String _claveIds = 'recordatorios_estudio_ids';

  /// Hora por defecto del recordatorio: 19:00.
  static const int minutosPorDefecto = 19 * 60;

  /// Planes de la cuenta (id del examen → plan).
  Map<String, PlanEstudio> leerPlanes(String cuentaId) {
    final String? crudo = _prefs.getString('$_clavePlanes.$cuentaId');
    if (crudo == null || crudo.isEmpty) {
      return <String, PlanEstudio>{};
    }
    try {
      return planesDesdeJson(jsonDecode(crudo));
    } on FormatException {
      return <String, PlanEstudio>{};
    }
  }

  Future<void> guardarPlanes(String cuentaId, Map<String, PlanEstudio> planes) =>
      _prefs.setString('$_clavePlanes.$cuentaId', jsonEncode(planesAJson(planes)));

  bool leerRecordatorioActivo() => _prefs.getBool(_claveActivo) ?? true;

  int leerMinutosRecordatorio() =>
      _prefs.getInt(_claveMinutos) ?? minutosPorDefecto;

  Future<void> guardarRecordatorio({required bool activo, required int minutos}) async {
    await _prefs.setBool(_claveActivo, activo);
    await _prefs.setInt(_claveMinutos, minutos);
  }

  /// Ids de las notificaciones programadas (para cancelarlas al reprogramar).
  List<int> leerIdsProgramados(String cuentaId) => <int>[
        for (final String s
            in _prefs.getStringList('$_claveIds.$cuentaId') ?? const <String>[])
          if (int.tryParse(s) != null) int.parse(s),
      ];

  Future<void> guardarIdsProgramados(String cuentaId, Iterable<int> ids) =>
      _prefs.setStringList(
        '$_claveIds.$cuentaId',
        <String>[for (final int id in ids) '$id'],
      );
}

/// `{examenId: plan}` en JSON (también lo usa el respaldo en la nube).
Map<String, dynamic> planesAJson(Map<String, PlanEstudio> planes) =>
    <String, dynamic>{
      for (final MapEntry<String, PlanEstudio> e in planes.entries)
        e.key: e.value.toJson(),
    };

Map<String, PlanEstudio> planesDesdeJson(Object? datos) => <String, PlanEstudio>{
      if (datos is Map)
        for (final MapEntry<Object?, Object?> e in datos.entries)
          if (e.value is Map)
            e.key.toString(): PlanEstudio.fromJson(
              <String, dynamic>{
                ...Map<String, dynamic>.from(e.value! as Map),
                'examenId': e.key.toString(),
              },
            ),
    };
