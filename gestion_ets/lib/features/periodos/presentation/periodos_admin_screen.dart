import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/admin_ui.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../domain/entities/periodo_ets.dart';
import 'periodo_form_screen.dart';
import 'periodos_provider.dart';

/// Pestaña **Periodos** del panel: lista de periodos de ETS con sus fechas.
class PeriodosAdminScreen extends ConsumerWidget {
  const PeriodosAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<PeriodoEts>> periodos =
        ref.watch(periodosAdminProvider);
    return Scaffold(
      body: periodos.when(
        loading: () => const LoadingView(mensaje: 'Cargando periodos…'),
        error: (Object error, StackTrace _) => ErrorView(
          mensaje: error is Failure
              ? error.message
              : 'No fue posible cargar los periodos',
          onReintentar: () => ref.invalidate(periodosAdminProvider),
        ),
        data: (List<PeriodoEts> lista) => RefreshIndicator(
          onRefresh: () => ref.refresh(periodosAdminProvider.future),
          child: ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 96),
            children: <Widget>[
              if (lista.isEmpty)
                const VistaVacia(
                  icono: Icons.date_range_outlined,
                  mensaje: 'No hay periodos. El scraper crea uno cuando la '
                      'página publica el calendario, o puedes crearlo tú.',
                ),
              for (final PeriodoEts p in lista) _FilaPeriodo(periodo: p),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'nuevo-periodo',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const PeriodoFormScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo periodo'),
      ),
    );
  }
}

/// Resumen de las fechas del administrador, p. ej.
/// `Inscripción: 05/01/2027 – 09/01/2027`.
String resumenFechasPeriodo(PeriodoEts p) {
  String rango(String nombre, DateTime? a, DateTime? b) {
    if (a == null && b == null) {
      return '';
    }
    final String inicio = a == null ? '?' : DateFormatter.fechaCorta(a);
    final String fin = b == null ? '?' : DateFormatter.fechaCorta(b);
    return '$nombre: $inicio – $fin';
  }

  final List<String> partes = <String>[
    rango('Inscripción', p.inscripcionInicio, p.inscripcionFin),
    rango('Exámenes', p.aplicacionInicio, p.aplicacionFin),
  ].where((String s) => s.isNotEmpty).toList();
  return partes.isEmpty ? 'Sin fechas del trámite' : partes.join('\n');
}

class _FilaPeriodo extends StatelessWidget {
  const _FilaPeriodo({required this.periodo});

  final PeriodoEts periodo;

  /// `05/01/2027 – 09/01/2027`, o vacío si no hay ninguna de las dos.
  static String _rango(DateTime? a, DateTime? b) {
    if (a == null && b == null) {
      return '';
    }
    final String inicio = a == null ? '?' : DateFormatter.fechaCorta(a);
    final String fin = b == null ? '?' : DateFormatter.fechaCorta(b);
    return '$inicio – $fin';
  }

  @override
  Widget build(BuildContext context) {
    final String inscripcion =
        _rango(periodo.inscripcionInicio, periodo.inscripcionFin);
    final String examenes =
        _rango(periodo.aplicacionInicio, periodo.aplicacionFin);
    return TarjetaAdmin(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PeriodoFormScreen(periodo: periodo),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TituloTarjeta(periodo.nombre),
          EtiquetasTarjeta(
            etiquetas: <Widget>[
              if (periodo.vigente)
                const EtiquetaEstado(
                  texto: 'Vigente',
                  icono: Icons.check_circle_outline_rounded,
                ),
              EtiquetaDato(
                icono: Icons.menu_book_outlined,
                texto: periodo.tieneExamenes
                    ? '${periodo.totalMaterias} materias'
                    : 'Sin materias todavía',
              ),
              EtiquetaDato(
                icono: Icons.how_to_reg_outlined,
                texto: inscripcion.isEmpty ? '' : 'Inscripción: $inscripcion',
              ),
              EtiquetaDato(
                icono: Icons.edit_calendar_outlined,
                texto: examenes.isEmpty ? '' : 'Exámenes: $examenes',
              ),
              if (inscripcion.isEmpty && examenes.isEmpty)
                const EtiquetaEstado(
                  texto: 'Sin fechas del trámite',
                  icono: Icons.info_outline_rounded,
                  tono: TonoEstado.neutro,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
