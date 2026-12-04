import 'package:flutter/material.dart';

import '../utils/date_formatter.dart';

/// Campo para elegir una fecha (sin hora) con el calendario de Material, con
/// botón para borrarla. Se usa en los formularios del administrador.
class CampoFecha extends StatelessWidget {
  const CampoFecha({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.onCambio,
    this.primera,
    this.ultima,
  });

  final String etiqueta;
  final DateTime? valor;
  final ValueChanged<DateTime?> onCambio;
  final DateTime? primera;
  final DateTime? ultima;

  Future<void> _elegir(BuildContext context) async {
    final DateTime hoy = DateTime.now();
    final DateTime? elegida = await showDatePicker(
      context: context,
      initialDate: valor ?? hoy,
      firstDate: primera ?? DateTime(hoy.year - 2),
      lastDate: ultima ?? DateTime(hoy.year + 3),
    );
    if (elegida != null) {
      onCambio(DateTime(elegida.year, elegida.month, elegida.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _elegir(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: etiqueta,
          prefixIcon: const Icon(Icons.event_outlined),
          suffixIcon: valor == null
              ? null
              : IconButton(
                  tooltip: 'Quitar fecha',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => onCambio(null),
                ),
        ),
        child: Text(valor == null ? 'Sin fecha' : DateFormatter.fechaLarga(valor!)),
      ),
    );
  }
}
