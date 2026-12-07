import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/features/auth/presentation/providers/auth_provider.dart';
import 'package:gestion_ets/features/catalogs/domain/entities/carrera.dart';
import 'package:gestion_ets/features/catalogs/presentation/providers/catalogo_provider.dart';
import 'package:gestion_ets/features/exams/domain/entities/examen.dart';
import 'package:gestion_ets/features/exams/presentation/providers/examen_search_provider.dart';
import 'package:gestion_ets/features/exams/presentation/screens/busqueda_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../helpers/datos_prueba.dart';

/// Resultados fijos, sin base de datos ni sincronización.
class _ResultadosFijos extends ResultadosBusqueda {
  @override
  FutureOr<List<Examen>> build() => <Examen>[
        for (int i = 0; i < 40; i++)
          examenDePrueba(id: 'e$i', unidadAprendizaje: 'Materia $i'),
      ];
}

class _SinCarreras extends CarrerasCatalogo {
  @override
  FutureOr<List<Carrera>> build() => const <Carrera>[];
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  testWidgets(
      'al avisar "volver arriba" la lista regresa al buscador', (tester) async {
    final ValueNotifier<int> volverArriba = ValueNotifier<int>(0);
    addTearDown(volverArriba.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          resultadosBusquedaProvider.overrideWith(_ResultadosFijos.new),
          carrerasCatalogoProvider.overrideWith(_SinCarreras.new),
          idCuentaActivaProvider.overrideWithValue(null),
        ],
        child: MaterialApp(home: BusquedaScreen(volverArriba: volverArriba)),
      ),
    );
    await tester.pumpAndSettle();

    // El texto del buscador es corto para que se vea completo.
    expect(find.text('Busca tu materia'), findsOneWidget);

    await tester.tap(find.textContaining('Ver toda la oferta'));
    await tester.pumpAndSettle();

    // De 40 materias se ven las primeras 15 y luego "Ver más".
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('ver-mas')),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Mostrando 15 de 40 materias'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey<String>('ver-mas')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('ver-mas')));
    await tester.pumpAndSettle();
    // El botón bajó: hay que desplazarse otra vez para verlo.
    await tester.scrollUntilVisible(
      find.text('Mostrando 30 de 40 materias'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Mostrando 30 de 40 materias'), findsOneWidget);

    // Baja hasta que el buscador ya no se ve.
    await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('Busca tu materia'), findsNothing);

    // Como tocar otra vez "Buscar" en el menú de abajo.
    volverArriba.value++;
    await tester.pumpAndSettle();
    expect(find.text('Busca tu materia'), findsOneWidget);
  });
}
