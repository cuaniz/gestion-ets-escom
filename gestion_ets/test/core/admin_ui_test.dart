import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_ets/core/widgets/admin_ui.dart';

/// Piezas visuales comunes del administrador.
void main() {
  Widget app(Widget hijo) => MaterialApp(home: Scaffold(body: hijo));

  testWidgets('la tarjeta muestra título, etiquetas y responde al toque',
      (WidgetTester tester) async {
    int toques = 0;
    await tester.pumpWidget(app(
      TarjetaAdmin(
        onTap: () => toques++,
        child: const Column(
          children: <Widget>[
            TituloTarjeta('REDES'),
            EtiquetasTarjeta(
              etiquetas: <Widget>[
                EtiquetaDato(icono: Icons.school_outlined, texto: 'ISC'),
                EtiquetaDato(icono: Icons.meeting_room_outlined, texto: ''),
                EtiquetaEstado(texto: 'Corregida', icono: Icons.edit_rounded),
              ],
            ),
          ],
        ),
      ),
    ));

    expect(find.text('REDES'), findsOneWidget);
    expect(find.text('ISC'), findsOneWidget);
    expect(find.text('Corregida'), findsOneWidget);
    // La etiqueta sin texto no dibuja su ícono.
    expect(find.byIcon(Icons.meeting_room_outlined), findsNothing);
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);

    await tester.tap(find.text('REDES'));
    expect(toques, 1);
  });

  testWidgets('la sección de formulario y la vista vacía muestran su texto',
      (WidgetTester tester) async {
    await tester.pumpWidget(app(
      const Column(
        children: <Widget>[
          SeccionFormulario(
            icono: Icons.info_outline,
            titulo: 'Inscripción',
            descripcion: 'Fechas del trámite',
            children: <Widget>[Text('campo')],
          ),
          VistaVacia(icono: Icons.inbox_outlined, mensaje: 'Nada por aquí'),
        ],
      ),
    ));

    expect(find.text('Inscripción'), findsOneWidget);
    expect(find.text('Fechas del trámite'), findsOneWidget);
    expect(find.text('campo'), findsOneWidget);
    expect(find.text('Nada por aquí'), findsOneWidget);
  });
}
