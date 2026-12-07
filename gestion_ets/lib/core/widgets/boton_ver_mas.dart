import 'package:flutter/material.dart';

/// Cuántos elementos se muestran de inicio y cuántos más se agregan con
/// cada "Ver más" en las listas largas de materias.
const int tamanoPagina = 15;

/// Siguiente límite al tocar "Ver más" (sin pasarse del total).
int siguienteLimite(int actual, int total) =>
    (actual + tamanoPagina).clamp(0, total);

/// Botón "Ver más" al final de una lista larga ("paginación" o "cargar
/// más"): la lista muestra solo los primeros [mostrados] de [total] y este
/// botón agrega otra página. Si ya se ve todo, no ocupa espacio.
class BotonVerMas extends StatelessWidget {
  const BotonVerMas({
    super.key,
    required this.mostrados,
    required this.total,
    required this.onVerMas,
    this.unidad = 'materias',
  });

  final int mostrados;
  final int total;
  final VoidCallback onVerMas;

  /// Qué se cuenta: "Mostrando 15 de 172 materias".
  final String unidad;

  @override
  Widget build(BuildContext context) {
    if (mostrados >= total) {
      return const SizedBox.shrink();
    }
    final int siguientes = (total - mostrados).clamp(0, tamanoPagina);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: <Widget>[
          Text(
            'Mostrando $mostrados de $total $unidad',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const ValueKey<String>('ver-mas'),
              onPressed: onVerMas,
              icon: const Icon(Icons.expand_more_rounded),
              label: Text('Ver más ($siguientes)'),
            ),
          ),
        ],
      ),
    );
  }
}
