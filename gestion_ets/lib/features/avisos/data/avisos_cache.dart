import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../domain/entities/aviso.dart';
import '../domain/usecases/obtener_avisos_usecase.dart';

/// Aviso en JSON para guardarlo en el teléfono.
Map<String, Object?> avisoAJson(Aviso a) => <String, Object?>{
      'id': a.id,
      'titulo': a.titulo,
      'texto': a.texto,
      'fecha': a.fecha.toIso8601String(),
      'enlace': a.enlace,
      'fijado': a.fijado,
      'fechasClave': <Map<String, Object?>>[
        for (final FechaClave f in a.fechasClave)
          <String, Object?>{
            'tipo': f.tipo.name,
            'descripcion': f.descripcion,
            'fecha': f.fecha.toIso8601String(),
          },
      ],
    };

Aviso avisoDesdeJson(Map<String, dynamic> j) => Aviso(
      id: j['id'] as String? ?? '',
      titulo: j['titulo'] as String? ?? '',
      texto: j['texto'] as String? ?? '',
      fecha: DateTime.tryParse(j['fecha'] as String? ?? '') ?? DateTime(2000),
      enlace: j['enlace'] as String? ?? '',
      fijado: j['fijado'] == true,
      fechasClave: <FechaClave>[
        for (final Object? f in (j['fechasClave'] as List<Object?>?) ?? const <Object?>[])
          if (f is Map<String, dynamic> && DateTime.tryParse(f['fecha'] as String? ?? '') != null)
            FechaClave(
              tipo: TipoFechaClave.desdeNombre(f['tipo'] as String?),
              fecha: DateTime.parse(f['fecha'] as String),
              descripcion: f['descripcion'] as String? ?? '',
            ),
      ],
    );

/// Últimos avisos descargados, guardados en `SharedPreferences` para verlos
/// sin internet.
class AvisosCachePreferencias implements AvisosCache {
  const AvisosCachePreferencias(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<AvisosGuardados?> leer() async {
    final String? crudo = _prefs.getString(AppConstants.prefAvisosGuardados);
    if (crudo == null) {
      return null;
    }
    try {
      final Map<String, dynamic> j = jsonDecode(crudo) as Map<String, dynamic>;
      return AvisosGuardados(
        avisos: <Aviso>[
          for (final Object? a in j['avisos'] as List<Object?>)
            avisoDesdeJson(a! as Map<String, dynamic>),
        ],
        guardadoEn: DateTime.parse(j['guardadoEn'] as String),
      );
    } on Object {
      return null; // Caché dañada: como si no hubiera.
    }
  }

  @override
  Future<void> guardar(AvisosGuardados guardados) =>
      _prefs.setString(
        AppConstants.prefAvisosGuardados,
        jsonEncode(<String, Object?>{
          'guardadoEn': guardados.guardadoEn.toIso8601String(),
          'avisos': guardados.avisos.map(avisoAJson).toList(),
        }),
      );
}
