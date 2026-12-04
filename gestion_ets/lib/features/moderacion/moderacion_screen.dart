import 'package:flutter/material.dart';

import '../grupos/presentation/grupos_reportados_lista.dart';
import '../tips/presentation/tips_reportados_lista.dart';

/// Panel → **Reportes**: lo que los alumnos reportaron (tips y grupos de
/// estudio), para que el administrador lo revise.
class ModeracionScreen extends StatelessWidget {
  const ModeracionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Reportes'),
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(icon: Icon(Icons.tips_and_updates_outlined), text: 'Tips'),
              Tab(icon: Icon(Icons.groups_outlined), text: 'Grupos'),
            ],
          ),
        ),
        body: const TabBarView(
          children: <Widget>[
            TipsReportadosLista(),
            GruposReportadosLista(),
          ],
        ),
      ),
    );
  }
}
