import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../exams/domain/entities/examen.dart';
import '../domain/plan_estudio.dart';
import 'plan_estudio_provider.dart';
import 'plan_estudio_screen.dart';

/// Acceso al **plan de estudio** desde el detalle de un examen de Mis ETS,
/// con el avance en porcentaje.
class TarjetaPlanEstudio extends ConsumerWidget {
  const TarjetaPlanEstudio({super.key, required this.examen});

  final Examen examen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlanEstudio? plan = ref.watch(planesEstudioProvider)[examen.id];
    final bool tieneTemas = plan != null && plan.temas.isNotEmpty;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          child: tieneTemas
              ? Text('${plan.porcentaje}%', style: const TextStyle(fontSize: 11))
              : const Icon(Icons.auto_stories_outlined),
        ),
        title: const Text(
          'Plan de estudio',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          tieneTemas
              ? '${plan.estudiados} de ${plan.temas.length} temas estudiados'
              : 'Captura los temas de la guía y la app los reparte por día',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PlanEstudioScreen(examen: examen),
          ),
        ),
      ),
    );
  }
}
