/// Conversión entre valores de Dart y el formato JSON de la API REST de
/// Firestore.
///
/// La API REST no recibe `{"materia": "Cálculo"}` sino cada valor con su
/// tipo: `{"materia": {"stringValue": "Cálculo"}}`. Estas funciones hacen esa
/// traducción en los dos sentidos.
library;

/// Convierte un valor de Dart en un valor de Firestore.
///
/// Acepta `null`, `bool`, `int`, `double`, `String`, `DateTime` (se guarda
/// como marca de tiempo), listas y mapas con claves de texto.
Map<String, Object?> aValorFirestore(Object? valor) {
  if (valor == null) {
    return <String, Object?>{'nullValue': null};
  }
  if (valor is bool) {
    return <String, Object?>{'booleanValue': valor};
  }
  if (valor is int) {
    // La API pide los enteros como texto para no perder precisión.
    return <String, Object?>{'integerValue': valor.toString()};
  }
  if (valor is double) {
    return <String, Object?>{'doubleValue': valor};
  }
  if (valor is String) {
    return <String, Object?>{'stringValue': valor};
  }
  if (valor is DateTime) {
    return <String, Object?>{
      'timestampValue': valor.toUtc().toIso8601String(),
    };
  }
  if (valor is List) {
    return <String, Object?>{
      'arrayValue': <String, Object?>{
        if (valor.isNotEmpty) 'values': valor.map(aValorFirestore).toList(),
      },
    };
  }
  if (valor is Map) {
    return <String, Object?>{
      'mapValue': <String, Object?>{
        'fields': aCamposFirestore(valor.cast<String, Object?>()),
      },
    };
  }
  throw ArgumentError.value(valor, 'valor', 'Tipo no soportado en Firestore');
}

/// Convierte un mapa de Dart en los `fields` de un documento de Firestore.
Map<String, Object?> aCamposFirestore(Map<String, Object?> datos) =>
    <String, Object?>{
      for (final MapEntry<String, Object?> campo in datos.entries)
        campo.key: aValorFirestore(campo.value),
    };

/// Convierte un valor de Firestore en un valor de Dart (inverso de
/// [aValorFirestore]).
Object? desdeValorFirestore(Map<String, Object?> valor) {
  if (valor.containsKey('nullValue')) {
    return null;
  }
  if (valor.containsKey('booleanValue')) {
    return valor['booleanValue'] as bool;
  }
  if (valor.containsKey('integerValue')) {
    return int.parse(valor['integerValue'].toString());
  }
  if (valor.containsKey('doubleValue')) {
    return (valor['doubleValue'] as num).toDouble();
  }
  if (valor.containsKey('stringValue')) {
    return valor['stringValue'] as String;
  }
  if (valor.containsKey('timestampValue')) {
    return DateTime.parse(valor['timestampValue'] as String);
  }
  if (valor.containsKey('arrayValue')) {
    final Map<String, Object?> arreglo =
        (valor['arrayValue'] as Map<String, Object?>?) ??
            const <String, Object?>{};
    return ((arreglo['values'] as List<Object?>?) ?? const <Object?>[])
        .map((Object? v) => desdeValorFirestore(v! as Map<String, Object?>))
        .toList();
  }
  if (valor.containsKey('mapValue')) {
    final Map<String, Object?> mapa =
        (valor['mapValue'] as Map<String, Object?>?) ??
            const <String, Object?>{};
    return desdeCamposFirestore(
      (mapa['fields'] as Map<String, Object?>?) ?? const <String, Object?>{},
    );
  }
  // Tipos que el scraper no usa (referencias, coordenadas, bytes).
  return null;
}

/// Convierte los `fields` de un documento de Firestore en un mapa de Dart.
Map<String, Object?> desdeCamposFirestore(Map<String, Object?> campos) =>
    <String, Object?>{
      for (final MapEntry<String, Object?> campo in campos.entries)
        campo.key: desdeValorFirestore(campo.value! as Map<String, Object?>),
    };
