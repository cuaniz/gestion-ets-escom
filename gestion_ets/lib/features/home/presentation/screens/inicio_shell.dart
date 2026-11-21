import 'package:flutter/material.dart';

import '../../../agenda/presentation/screens/agenda_screen.dart';
import '../../../ets_process/presentation/screens/guia_ets_screen.dart';
import '../../../exams/presentation/screens/busqueda_screen.dart';

/// Cascarón del **Módulo Público (Consulta)**: agrupa el Buscador Inteligente,
/// Mis ETS (calendario personal + control de pago y trámite) y la Guía ETS
/// oficial del IPN/ESCOM tras una barra de navegación inferior Material 3.
///
/// Cada destino conserva su propio `Scaffold`/`AppBar`; el `IndexedStack`
/// preserva su estado (filtros de búsqueda, mes seleccionado, verificador) al
/// cambiar de pestaña.
class InicioShell extends StatefulWidget {
  const InicioShell({super.key});

  @override
  State<InicioShell> createState() => _InicioShellState();
}

class _InicioShellState extends State<InicioShell> {
  int _indiceSeleccionado = 0;

  void _cambiarTab(int indice) {
    setState(() => _indiceSeleccionado = indice);
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pantallas = <Widget>[
      BusquedaScreen(onIrAGuia: () => _cambiarTab(2)),
      AgendaScreen(
        onIrABuscar: () => _cambiarTab(0),
        onIrAGuia: () => _cambiarTab(2),
      ),
      const GuiaEtsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _indiceSeleccionado,
        children: pantallas,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indiceSeleccionado,
        onDestinationSelected: _cambiarTab,
        destinations: const <Widget>[
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Buscar',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Mis ETS',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Guía ETS',
          ),
        ],
      ),
    );
  }
}
