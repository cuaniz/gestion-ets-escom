import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../routing/app_router.dart';
import '../../../auth/domain/entities/usuario.dart';
import '../../../avisos/presentation/avisos_admin_screen.dart';
import '../../../periodos/presentation/periodos_admin_screen.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../catalogs/presentation/screens/catalogos_screen.dart';
import '../../../dashboard/presentation/screens/dashboard_screen.dart';
import '../../../exams/presentation/screens/calendario_admin_screen.dart';

/// Cascarón del **Módulo Administrativo (Gestión)**: agrupa Panel (con la
/// bitácora del scraper), correcciones del calendario oficial, Avisos,
/// Periodos y Catálogos detrás de una barra de navegación inferior
/// Material 3, con acceso rápido al perfil del usuario y cierre de sesión JWT.
class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen> {
  int _indiceSeleccionado = 0;

  static const List<_Destino> _destinos = <_Destino>[
    _Destino('Panel', Icons.dashboard_outlined, Icons.dashboard_rounded, DashboardScreen()),
    _Destino('Calendario', Icons.event_note_outlined, Icons.event_note_rounded, CalendarioAdminScreen()),
    _Destino('Avisos', Icons.campaign_outlined, Icons.campaign_rounded, AvisosAdminScreen()),
    _Destino('Periodos', Icons.date_range_outlined, Icons.date_range_rounded, PeriodosAdminScreen()),
    _Destino('Catálogos', Icons.folder_open_outlined, Icons.folder_rounded, CatalogosScreen()),
  ];

  @override
  Widget build(BuildContext context) {
    final Usuario? usuario = ref.watch(sesionAuthProvider).valueOrNull;
    final String avatarPath = usuario?.avatarPath ?? '';
    final bool tieneAvatar =
        avatarPath.isNotEmpty && File(avatarPath).existsSync();

    return Scaffold(
      appBar: AppBar(
        title: Text(_destinos[_indiceSeleccionado].titulo),
        actions: <Widget>[
          PopupMenuButton<String>(
            tooltip: 'Cuenta',
            icon: CircleAvatar(
              backgroundImage:
                  tieneAvatar ? FileImage(File(avatarPath)) : null,
              child: tieneAvatar
                  ? null
                  : const Icon(Icons.person_rounded, size: 20),
            ),
            onSelected: (String accion) {
              if (accion == 'perfil') {
                Navigator.of(context).pushNamed(RutasApp.perfil);
              } else if (accion == 'salir') {
                _confirmarCierreSesion(context);
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                enabled: false,
                child: Text(
                  usuario?.nombreCompleto ?? 'Cuenta administrativa',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (usuario != null)
                PopupMenuItem<String>(
                  enabled: false,
                  child: Text('${usuario.rol.etiqueta} · ${usuario.identificadorVisible}'),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'perfil',
                child: ListTile(
                  leading: Icon(Icons.manage_accounts_outlined),
                  title: Text('Mi perfil y preferencias'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem<String>(
                value: 'salir',
                child: ListTile(
                  leading: Icon(Icons.logout_rounded),
                  title: Text('Cerrar sesión'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: IndexedStack(
        index: _indiceSeleccionado,
        children: _destinos.map((_Destino d) => d.pantalla).toList(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indiceSeleccionado,
        onDestinationSelected: (int indice) => setState(() => _indiceSeleccionado = indice),
        destinations: _destinos
            .map((_Destino d) => NavigationDestination(
                  icon: Icon(d.icono),
                  selectedIcon: Icon(d.iconoSeleccionado),
                  label: d.titulo,
                ))
            .toList(),
      ),
    );
  }

  Future<void> _confirmarCierreSesion(BuildContext context) async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext contexto) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text(
          '¿Seguro que deseas salir del panel administrativo y revocar tu token JWT?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmar != true || !context.mounted) return;
    try {
      await ref.read(sesionAuthProvider.notifier).cerrarSesion();
    } on Failure catch (error) {
      if (context.mounted) mostrarErrorEnSnackbar(context, error);
    }
  }
}

class _Destino {
  const _Destino(this.titulo, this.icono, this.iconoSeleccionado, this.pantalla);

  final String titulo;
  final IconData icono;
  final IconData iconoSeleccionado;
  final Widget pantalla;
}
