import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/tip.dart';
import 'tips_materia_screen.dart';
import 'tips_provider.dart';

/// Acceso a los **tips de la materia** desde el detalle de un examen, con
/// cuántos hay y el más útil de muestra.
class TarjetaTipsMateria extends ConsumerWidget {
  const TarjetaTipsMateria({super.key, required this.materia});

  final String materia;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Tip>> tips = ref.watch(tipsMateriaProvider(materia));
    final String subtitulo = tips.when(
      loading: () => 'Cargando…',
      error: (Object _, StackTrace __) =>
          'Necesitas internet para ver los tips',
      data: (List<Tip> lista) => lista.isEmpty
          ? 'Aún no hay tips. ¡Comparte el tuyo!'
          : '${lista.length} ${lista.length == 1 ? 'tip' : 'tips'} · '
              '"${_recortar(lista.first.texto)}"',
    );
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.tips_and_updates_outlined)),
        title: const Text(
          'Tips de alumnos',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(subtitulo, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TipsMateriaScreen(materia: materia),
          ),
        ),
      ),
    );
  }

  static String _recortar(String texto) =>
      texto.length <= 80 ? texto : '${texto.substring(0, 80)}…';
}
