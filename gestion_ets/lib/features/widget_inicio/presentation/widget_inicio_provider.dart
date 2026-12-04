import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../agenda/presentation/providers/agenda_provider.dart';
import '../../exams/domain/entities/examen.dart';
import '../data/widget_inicio_service.dart';
import '../domain/proximos_ets_widget.dart';

final Provider<WidgetInicioService> widgetInicioServiceProvider =
    Provider<WidgetInicioService>(
  (Ref ref) => const HomeWidgetInicioService(),
);

/// Mantiene el widget de pantalla de inicio al día: cada vez que cambia
/// Mis ETS (o la cuenta activa) le manda los próximos ETS. Sin sesión, Mis
/// ETS viene vacío y el widget muestra "Sin ETS próximos".
final FutureProvider<void> actualizacionWidgetInicioProvider =
    FutureProvider<void>((Ref ref) async {
  final List<Examen>? misEts =
      ref.watch(ref.watch(agendaCuentaActivaProvider)).valueOrNull;
  if (misEts == null) {
    return; // Todavía cargando.
  }
  await ref
      .read(widgetInicioServiceProvider)
      .actualizar(proximosEtsParaWidget(misEts, DateTime.now()));
});
