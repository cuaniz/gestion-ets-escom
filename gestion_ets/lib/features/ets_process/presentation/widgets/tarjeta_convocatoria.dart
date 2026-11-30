import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/ets_proceso_models.dart';
import '../../domain/services/calculadora_ets.dart';

/// Convocatoria vigente como línea de tiempo de tres pasos (Registro SAES,
/// Pago y validación, Aplicación), con acceso opcional a la guía del trámite.
class TarjetaConvocatoria extends StatelessWidget {
  const TarjetaConvocatoria({
    super.key,
    required this.convocatoria,
    this.onIrAGuia,
  });

  final ConvocatoriaEts convocatoria;
  final VoidCallback? onIrAGuia;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        gradient: AppTheme.gradienteEscom,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  convocatoria.periodo,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              if (onIrAGuia != null)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: onIrAGuia,
                  child: const Text('¿Cómo inscribirme?'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _Paso(
                icono: Icons.how_to_reg_outlined,
                titulo: 'Registro SAES',
                fechas: convocatoria.fechasRegistroSaes,
              ),
              _Paso(
                icono: Icons.payments_outlined,
                titulo: 'Pago y validación',
                fechas: convocatoria.fechasPagoValidacion,
              ),
              _Paso(
                icono: Icons.edit_note_rounded,
                titulo: 'Aplicación',
                fechas: convocatoria.fechasAplicacion,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${CalculadoraEts.formatearPesos(convocatoria.costoPorExamen)} por ETS',
            style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({
    required this.icono,
    required this.titulo,
    required this.fechas,
  });

  final IconData icono;
  final String titulo;
  final String fechas;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icono, color: Colors.white, size: 18),
          const SizedBox(height: 4),
          Text(
            titulo,
            style: const TextStyle(
              color: Color(0xD9FFFFFF),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            fechas,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
