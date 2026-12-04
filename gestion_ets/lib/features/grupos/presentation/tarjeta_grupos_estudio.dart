import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/grupo_estudio.dart';
import 'grupos_estudio_screen.dart';
import 'grupos_provider.dart';

/// Acceso a los **grupos de estudio** de la materia en el periodo del
/// examen, desde su detalle.
class TarjetaGruposEstudio extends ConsumerWidget {
  const TarjetaGruposEstudio({
    super.key,
    required this.materia,
    required this.periodo,
  });

  final String materia;
  final String periodo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<GrupoEstudio>> grupos =
        ref.watch(gruposMateriaProvider((materia: materia, periodo: periodo)));
    final String subtitulo = grupos.when(
      loading: () => 'Cargando…',
      error: (Object _, StackTrace __) =>
          'Necesitas internet para ver los grupos',
      data: (List<GrupoEstudio> lista) => lista.isEmpty
          ? 'Aún no hay grupos para el periodo $periodo. ¡Crea uno!'
          : '${lista.length} ${lista.length == 1 ? 'grupo' : 'grupos'} '
              'del periodo $periodo',
    );
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.groups_outlined)),
        title: const Text(
          'Grupos de estudio',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(subtitulo),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                GruposEstudioScreen(materia: materia, periodo: periodo),
          ),
        ),
      ),
    );
  }
}
