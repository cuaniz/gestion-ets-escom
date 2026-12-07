import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../agenda/presentation/providers/agenda_provider.dart';
import '../../../agenda/presentation/providers/dia_examen_provider.dart';
import '../../../agenda/presentation/providers/respaldo_provider.dart';
import '../../../agenda/presentation/screens/dia_examen_screen.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../exams/domain/entities/examen.dart';
import '../../../notifications/presentation/providers/revision_avisos_provider.dart';
import '../../../avisos/presentation/avisos_screen.dart';
import '../../../ets_process/presentation/screens/guia_ets_screen.dart';
import '../../../exams/presentation/screens/busqueda_screen.dart';
import '../../../profile/presentation/screens/perfil_screen.dart';
import '../../../plan_estudio/presentation/plan_estudio_provider.dart';
import '../../../widget_inicio/presentation/widget_inicio_provider.dart';
import 'inicio_screen.dart';

/// Cascarón del **Módulo Público**: Inicio (resumen y agenda de Mis ETS),
/// Buscador, Avisos oficiales, Guía ETS oficial del IPN/ESCOM y Mi Perfil, tras una barra de
/// navegación inferior Material 3.
class InicioShell extends ConsumerStatefulWidget {
  const InicioShell({super.key});

  @override
  ConsumerState<InicioShell> createState() => _InicioShellState();
}

class _InicioShellState extends ConsumerState<InicioShell> {
  static const int _tabInicio = 0;
  static const int _tabBuscar = 1;
  static const int _tabAvisos = 2;
  static const int _tabGuia = 3;

  int _indiceSeleccionado = _tabInicio;

  /// Cuenta para la que ya se revisó si hoy hay ETS.
  String? _revisadoPara;

  /// El día de un ETS abre sola la pantalla del examen (una vez al día).
  Future<void> _revisarDiaExamen(String cuentaId, List<Examen> misEts) async {
    final bool abrir = await abrirDiaExamenHoy(
      local: ref.read(etsProcesoLocalDataSourceProvider),
      cuentaId: cuentaId,
      examenes: misEts,
      ahora: DateTime.now(),
    );
    if (abrir && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const DiaExamenScreen()),
      );
    }
  }

  /// Sube 1 cada vez que se toca "Buscar" estando ya en Buscar; la pantalla
  /// de búsqueda lo escucha y regresa al principio de la lista.
  final ValueNotifier<int> _buscarOtraVez = ValueNotifier<int>(0);

  /// Sube 1 cada vez que se entra a "Avisos"; la pantalla de avisos lo
  /// escucha y vuelve a descargarlos.
  final ValueNotifier<int> _entroAAvisos = ValueNotifier<int>(0);

  @override
  void dispose() {
    _buscarOtraVez.dispose();
    _entroAAvisos.dispose();
    super.dispose();
  }

  void _cambiarTab(int indice) {
    if (indice == _tabBuscar && _indiceSeleccionado == _tabBuscar) {
      _buscarOtraVez.value++;
      return;
    }
    if (indice == _tabAvisos) {
      _entroAAvisos.value++;
    }
    setState(() => _indiceSeleccionado = indice);
  }

  @override
  Widget build(BuildContext context) {
    // Recupera / sube el respaldo de Mis ETS al entrar con una cuenta.
    ref.watch(restauracionRespaldoProvider);
    // Avisos nuevos y recordatorios de fechas clave (al abrir la app).
    ref.watch(revisionAvisosProvider);
    // Widget de pantalla de inicio con el próximo ETS (Android).
    ref.watch(actualizacionWidgetInicioProvider);
    // Recordatorios diarios de los planes de estudio.
    ref.watch(recordatoriosEstudioProvider);
    final String? cuentaId = ref.watch(idCuentaActivaProvider);
    final List<Examen>? misEts =
        ref.watch(ref.watch(agendaCuentaActivaProvider)).valueOrNull;
    if (cuentaId != null && misEts != null && _revisadoPara != cuentaId) {
      _revisadoPara = cuentaId;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _revisarDiaExamen(cuentaId, misEts),
      );
    }
    final List<Widget> pantallas = <Widget>[
      InicioScreen(
        onIrABuscar: () => _cambiarTab(_tabBuscar),
        onIrAGuia: () => _cambiarTab(_tabGuia),
      ),
      BusquedaScreen(volverArriba: _buscarOtraVez),
      AvisosScreen(alMostrarse: _entroAAvisos),
      const GuiaEtsScreen(),
      const PerfilScreen(),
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
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Buscar',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign_rounded),
            label: 'Avisos',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Guía ETS',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
