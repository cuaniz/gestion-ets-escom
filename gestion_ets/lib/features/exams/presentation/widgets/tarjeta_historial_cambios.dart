import 'package:flutter/material.dart';

import '../../../../core/utils/date_formatter.dart';
import '../../domain/entities/examen.dart';

/// **Historial de cambios** de un examen (F2.1): lo que cambió en el
/// calendario oficial (fecha, horario, salón o nota), del más reciente al
/// más viejo. No se muestra si nunca cambió.
class TarjetaHistorialCambios extends StatelessWidget {
  const TarjetaHistorialCambios({super.key, required this.cambios});

  final List<CambioExamen> cambios;

  @override
  Widget build(BuildContext context) {
    if (cambios.isEmpty) {
      return const SizedBox.shrink();
    }
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    final List<CambioExamen> recientes = cambios.reversed.toList();
    return Card(
      child: ExpansionTile(
        leading: Icon(Icons.history_rounded, color: esquema.primary),
        title: Text(
          'Historial de cambios (${cambios.length})',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          'Último: ${recientes.first.etiqueta.toLowerCase()} · '
          '${DateFormatter.fechaCorta(recientes.first.fecha)}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: <Widget>[
          for (final CambioExamen c in recientes)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${c.etiqueta} · ${DateFormatter.fechaCorta(c.fecha)} '
                    '${DateFormatter.hora(c.fecha)}',
                    style: texto.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Antes: ${c.antes.isEmpty ? '(vacío)' : c.antes}',
                    style: texto.bodySmall?.copyWith(
                      color: esquema.onSurfaceVariant,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  Text(
                    'Ahora: ${c.despues.isEmpty ? '(vacío)' : c.despues}',
                    style: texto.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
