import 'package:flutter/material.dart';

import '../../domain/entities/examen.dart';

/// Avisos importantes que se leen de la nota del coordinador o del salón.
enum AvisoExamen {
  requiereProyecto('Requiere proyecto', Icons.assignment_late_outlined),
  enviarCorreo('Enviar correo', Icons.mark_email_unread_outlined),
  cambioDeSalon('Cambió de salón', Icons.swap_horiz_rounded);

  const AvisoExamen(this.etiqueta, this.icono);

  final String etiqueta;
  final IconData icono;
}

/// Avisos de una materia: cuentan si aparecen en **cualquiera** de sus
/// horarios. Siempre en el mismo orden.
List<AvisoExamen> avisosDe(Iterable<Examen> examenes) => <AvisoExamen>[
      if (examenes.any((Examen e) => e.requiereProyecto == true))
        AvisoExamen.requiereProyecto,
      if (examenes.any((Examen e) => e.requiereCorreo))
        AvisoExamen.enviarCorreo,
      if (examenes.any((Examen e) => e.huboCambioDeSalon))
        AvisoExamen.cambioDeSalon,
    ];

/// Etiquetas resaltadas ("Requiere proyecto", "Enviar correo", "Cambió de
/// salón"). No ocupa espacio si no hay avisos.
class EtiquetasAvisoExamen extends StatelessWidget {
  const EtiquetasAvisoExamen({super.key, required this.examenes});

  final List<Examen> examenes;

  @override
  Widget build(BuildContext context) {
    final List<AvisoExamen> avisos = avisosDe(examenes);
    if (avisos.isEmpty) {
      return const SizedBox.shrink();
    }
    final ColorScheme esquema = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        for (final AvisoExamen aviso in avisos)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: esquema.tertiaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(aviso.icono, size: 14, color: esquema.onTertiaryContainer),
                const SizedBox(width: 4),
                Text(
                  aviso.etiqueta,
                  style: TextStyle(
                    color: esquema.onTertiaryContainer,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
