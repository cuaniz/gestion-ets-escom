import 'package:cloud_firestore/cloud_firestore.dart';

/// Convierte fechas guardadas como `AAAA-MM-DD`, `Timestamp` o `DateTime`.
DateTime? fechaDesdeFirestore(Object? valor) => switch (valor) {
      Timestamp t => t.toDate(),
      DateTime d => d,
      String s => DateTime.tryParse(s),
      _ => null,
    };

/// Día en formato `AAAA-MM-DD` (así guarda las fechas el scraper).
String? diaIso(DateTime? fecha) => fecha == null
    ? null
    : '${fecha.year.toString().padLeft(4, '0')}-'
        '${fecha.month.toString().padLeft(2, '0')}-'
        '${fecha.day.toString().padLeft(2, '0')}';
