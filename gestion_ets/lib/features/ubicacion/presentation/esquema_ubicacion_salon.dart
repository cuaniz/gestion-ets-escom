import 'package:flutter/material.dart';

import '../../exams/domain/entities/examen.dart';
import '../domain/ubicacion_salon.dart';

/// Esquema (no a escala) de los edificios de la ESCOM con sus pisos. Resalta
/// el edificio del examen y marca el piso con el número de salón. Se dibuja
/// en la app, así que funciona sin internet.
class EsquemaUbicacionSalon extends StatelessWidget {
  const EsquemaUbicacionSalon({super.key, required this.ubicacion});

  final UbicacionSalon ubicacion;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme textos = Theme.of(context).textTheme;

    Widget pisoDe(int edificio, int piso) {
      final bool esEdificio = edificio == ubicacion.edificio;
      final bool esAqui = esEdificio && piso == ubicacion.piso;
      return Container(
        key: esAqui ? const Key('piso-del-examen') : null,
        height: 30,
        margin: const EdgeInsets.only(top: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: esAqui
              ? esquema.primary
              : esEdificio
                  ? esquema.primaryContainer
                  : esquema.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          esAqui
              ? ubicacion.salones
                  .map((int n) => n.toString().padLeft(2, '0'))
                  .join(', ')
              : (piso == 0 ? 'PB' : '$piso'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textos.labelSmall?.copyWith(
            color: esAqui
                ? esquema.onPrimary
                : esEdificio
                    ? esquema.onPrimaryContainer
                    : esquema.onSurfaceVariant,
            fontWeight: esAqui ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      );
    }

    return Semantics(
      label: 'Esquema de los edificios. Tu examen es en ${ubicacion.descripcion}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (int e = 1; e <= edificiosEscom; e++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: e == ubicacion.edificio
                              ? esquema.primary
                              : esquema.outlineVariant,
                          width: e == ubicacion.edificio ? 2 : 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: <Widget>[
                          Text(
                            'Edif. $e',
                            style: textos.labelMedium?.copyWith(
                              fontWeight: e == ubicacion.edificio
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                          // De arriba hacia abajo: último piso … planta baja.
                          for (int p = pisosEscom - 1; p >= 0; p--) pisoDe(e, p),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ubicacion.descripcion,
            textAlign: TextAlign.center,
            style: textos.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'Esquema aproximado: no muestra dónde está cada edificio en el campus.',
            textAlign: TextAlign.center,
            style: textos.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta "Ubicación del salón" para el detalle de un examen. No se muestra
/// si el salón no trae un código que siga la convención.
class TarjetaUbicacionSalon extends StatelessWidget {
  const TarjetaUbicacionSalon({
    super.key,
    required this.examen,
    this.margenSuperior = 0,
  });

  final Examen examen;

  /// Espacio arriba de la tarjeta (solo si se muestra).
  final double margenSuperior;

  @override
  Widget build(BuildContext context) {
    final UbicacionSalon? ubicacion = interpretarSalon(examen.salonNombre);
    if (ubicacion == null) return const SizedBox.shrink();
    final Widget tarjeta = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.apartment_rounded),
                const SizedBox(width: 8),
                Text(
                  'Ubicación del salón',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            EsquemaUbicacionSalon(ubicacion: ubicacion),
          ],
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: margenSuperior),
      child: tarjeta,
    );
  }
}
