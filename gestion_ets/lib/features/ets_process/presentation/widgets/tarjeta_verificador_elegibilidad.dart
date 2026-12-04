import 'package:flutter/material.dart';

import '../../domain/entities/elegibilidad.dart';
import '../../domain/entities/ets_proceso_models.dart';

/// **Verificador de elegibilidad** (F2.4): hace las preguntas de una en una
/// (solo las que cambian el resultado) y al final dice si el alumno puede
/// presentar y qué documentos necesita. Las respuestas no se guardan.
class TarjetaVerificadorElegibilidad extends StatefulWidget {
  const TarjetaVerificadorElegibilidad({
    super.key,
    required this.reglas,
    required this.documentos,
    this.hayTraslapes = false,
  });

  final ReglasElegibilidad reglas;

  /// Documentos de la guía, para mostrar el nombre de los que pide la regla.
  final List<DocumentoRequisito> documentos;

  /// `true` si en Mis ETS hay exámenes el mismo día y turno.
  final bool hayTraslapes;

  @override
  State<TarjetaVerificadorElegibilidad> createState() =>
      _TarjetaVerificadorElegibilidadState();
}

class _TarjetaVerificadorElegibilidadState
    extends State<TarjetaVerificadorElegibilidad> {
  /// Respuestas en el orden en que se dieron (para poder regresar).
  final List<MapEntry<String, bool>> _respuestas = <MapEntry<String, bool>>[];

  Map<String, bool> get _mapa => Map<String, bool>.fromEntries(_respuestas);

  void _responder(String preguntaId, bool valor) =>
      setState(() => _respuestas.add(MapEntry<String, bool>(preguntaId, valor)));

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    final Map<String, bool> respuestas = _mapa;
    final ReglaElegibilidad? resultado = widget.reglas.resultado(respuestas);
    final PreguntaElegibilidad? pregunta =
        resultado == null ? widget.reglas.siguientePregunta(respuestas) : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.fact_check_rounded, color: esquema.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '¿Puedo presentar un ETS?',
                    style: texto.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                if (_respuestas.isNotEmpty)
                  IconButton(
                    tooltip: 'Empezar de nuevo',
                    icon: const Icon(Icons.restart_alt_rounded),
                    onPressed: () => setState(_respuestas.clear),
                  ),
              ],
            ),
            if (_respuestas.isEmpty)
              Text(
                'Responde unas preguntas y te decimos si puedes presentar y '
                'qué documentos necesitas.',
                style: texto.bodySmall,
              ),
            for (final MapEntry<String, bool> r in _respuestas)
              _respuestaDada(context, r),
            const SizedBox(height: 8),
            if (pregunta != null) _pregunta(context, pregunta),
            if (resultado != null) _resultado(context, resultado),
          ],
        ),
      ),
    );
  }

  Widget _respuestaDada(BuildContext context, MapEntry<String, bool> r) {
    final PreguntaElegibilidad? p = widget.reglas.preguntas
        .where((PreguntaElegibilidad p) => p.id == r.key)
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: <Widget>[
          Icon(
            r.value ? Icons.check_circle_outline : Icons.cancel_outlined,
            size: 18,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${p?.texto ?? r.key} ${r.value ? 'Sí' : 'No'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pregunta(BuildContext context, PreguntaElegibilidad p) {
    final TextTheme texto = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          p.texto,
          style: texto.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (p.ayuda.isNotEmpty) ...<Widget>[
          const SizedBox(height: 2),
          Text(p.ayuda, style: texto.bodySmall),
        ],
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: FilledButton(
                onPressed: () => _responder(p.id, true),
                child: const Text('Sí'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _responder(p.id, false),
                child: const Text('No'),
              ),
            ),
          ],
        ),
        if (_respuestas.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(_respuestas.removeLast),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Atrás'),
            ),
          ),
      ],
    );
  }

  Widget _resultado(BuildContext context, ReglaElegibilidad r) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme texto = Theme.of(context).textTheme;
    final List<DocumentoRequisito> docs = <DocumentoRequisito>[
      for (final String id in r.documentos)
        ...widget.documentos.where((DocumentoRequisito d) => d.id == id),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: r.elegible
            ? esquema.primaryContainer.withValues(alpha: 0.6)
            : esquema.errorContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                r.elegible ? Icons.verified_rounded : Icons.warning_amber_rounded,
                color: r.elegible ? esquema.primary : esquema.error,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  r.titulo,
                  style:
                      texto.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (r.detalle.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(r.detalle, style: texto.bodySmall),
          ],
          if (r.recomendacion.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Qué hacer: ${r.recomendacion}',
              style: texto.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
          if (docs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'Documentos que necesitas',
              style: texto.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            for (final DocumentoRequisito d in docs)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(Icons.description_outlined, size: 18),
                    const SizedBox(width: 6),
                    Expanded(child: Text(d.titulo, style: texto.bodySmall)),
                  ],
                ),
              ),
          ],
          if (r.elegible && widget.hayTraslapes) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'Ojo: en Mis ETS tienes exámenes el mismo día y turno. '
              'Cambia uno de turno antes de inscribirte.',
              style: texto.bodySmall?.copyWith(
                color: esquema.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
