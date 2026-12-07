import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/widgets/boton_ver_mas.dart';

/// Botón "Ver más" de las listas largas de materias.
void main() {
  test('siguienteLimite agrega una página sin pasarse del total', () {
    expect(siguienteLimite(15, 172), 30);
    expect(siguienteLimite(165, 172), 172);
  });

  testWidgets('dice cuántas se ven y desaparece cuando ya se ven todas',
      (WidgetTester tester) async {
    int toques = 0;
    Widget app(int mostrados) => MaterialApp(
          home: Scaffold(
            body: BotonVerMas(
              mostrados: mostrados,
              total: 20,
              onVerMas: () => toques++,
            ),
          ),
        );

    await tester.pumpWidget(app(15));
    expect(find.text('Mostrando 15 de 20 materias'), findsOneWidget);
    expect(find.text('Ver más (5)'), findsOneWidget);
    await tester.tap(find.text('Ver más (5)'));
    expect(toques, 1);

    await tester.pumpWidget(app(20));
    expect(find.byKey(const ValueKey<String>('ver-mas')), findsNothing);
  });
}
