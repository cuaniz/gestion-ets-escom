import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/admin_ui.dart';
import '../../../../core/widgets/boton_ver_mas.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../domain/entities/materia_oficial.dart';
import '../providers/calendario_admin_provider.dart';
import 'correccion_materia_screen.dart';

/// Pestaña **Calendario** del panel de administración: las materias del
/// calendario oficial tal como están en la nube, agrupadas por día. Tocar
/// una abre el formulario para corregirla u ocultarla. No hay altas ni
/// bajas: los exámenes vienen de la página oficial (los carga el scraper).
///
/// Al volver de una corrección, la lista baja hasta esa materia y la
/// resalta un momento (si cambió de fecha, cambió de grupo).
class CalendarioAdminScreen extends ConsumerStatefulWidget {
  const CalendarioAdminScreen({super.key});

  @override
  ConsumerState<CalendarioAdminScreen> createState() =>
      _CalendarioAdminScreenState();
}

class _CalendarioAdminScreenState extends ConsumerState<CalendarioAdminScreen> {
  String _texto = '';
  bool _soloConCambios = false;

  /// Materia recién corregida: se resalta durante unos segundos.
  String? _resaltada;

  /// Si todavía hay que bajar hasta [_resaltada] cuando termine de recargar.
  bool _llevarAResaltada = false;

  /// Cuántas materias se ven ("Ver más" agrega otras [tamanoPagina]).
  int _limite = tamanoPagina;
  Timer? _quitarResaltado;

  /// Una llave por materia para poder bajar hasta ella.
  final Map<String, GlobalKey> _llaves = <String, GlobalKey>{};

  @override
  void dispose() {
    _quitarResaltado?.cancel();
    super.dispose();
  }

  GlobalKey _llaveDe(String id) => _llaves.putIfAbsent(id, GlobalKey.new);

  Future<void> _abrir(MateriaOficial materia) async {
    final String? guardada = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => CorreccionMateriaScreen(materia: materia),
      ),
    );
    if (guardada == null || !mounted) {
      return;
    }
    _quitarResaltado?.cancel();
    setState(() {
      _resaltada = guardada;
      _llevarAResaltada = true;
    });
    _quitarResaltado = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _resaltada = null);
      }
    });
  }

  /// Baja hasta la materia resaltada cuando la lista ya tiene los datos
  /// nuevos (la corrección recarga el calendario).
  void _bajarSiHaceFalta(bool recargando) {
    if (!_llevarAResaltada || recargando || _resaltada == null) {
      return;
    }
    _llevarAResaltada = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? destino = _llaves[_resaltada]?.currentContext;
      if (destino != null && destino.mounted) {
        Scrollable.ensureVisible(
          destino,
          alignment: 0.3,
          duration: const Duration(milliseconds: 400),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<MateriaOficial>> materias =
        ref.watch(calendarioAdminProvider);
    return materias.when(
      loading: () => const LoadingView(mensaje: 'Cargando calendario…'),
      error: (Object error, StackTrace _) => ErrorView(
        mensaje: error is Failure
            ? error.message
            : 'No fue posible cargar el calendario',
        onReintentar: () => ref.invalidate(calendarioAdminProvider),
      ),
      data: (List<MateriaOficial> todas) {
        _bajarSiHaceFalta(materias.isLoading);
        final List<MateriaOficial> visibles = filtrarMaterias(
          todas,
          texto: _texto,
          soloConCambios: _soloConCambios,
        );
        final int conCambios = todas
            .where((MateriaOficial m) => m.tieneCorrecciones || m.oculto)
            .length;
        final List<MapEntry<String, List<MateriaOficial>>> dias =
            agruparPorDia(visibles);
        // Orden en pantalla (por día) para saber cuáles caben en el límite.
        final List<MateriaOficial> enOrden = <MateriaOficial>[
          for (final MapEntry<String, List<MateriaOficial>> d in dias)
            ...d.value,
        ];
        // Si la materia recién corregida quedó más abajo, se abre la lista
        // hasta ella para poder bajar y resaltarla.
        if (_llevarAResaltada && _resaltada != null) {
          final int i =
              enOrden.indexWhere((MateriaOficial m) => m.id == _resaltada);
          if (i >= _limite) {
            _limite = i + 1;
          }
        }
        final int mostrar = _limite.clamp(0, enOrden.length);
        final Set<String> idsVisibles = <String>{
          for (final MateriaOficial m in enOrden.take(mostrar)) m.id,
        };
        // Column dentro de SingleChildScrollView (y no un ListView) para que
        // todas las tarjetas existan y se pueda bajar hasta cualquiera.
        return RefreshIndicator(
          onRefresh: () => ref.refresh(calendarioAdminProvider.future),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar materia',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (String t) => setState(() {
                      _texto = t;
                      _limite = tamanoPagina;
                    }),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _Resumen(
                    total: todas.length,
                    conCambios: conCambios,
                    soloConCambios: _soloConCambios,
                    onSoloConCambios: (bool v) => setState(() {
                      _soloConCambios = v;
                      _limite = tamanoPagina;
                    }),
                  ),
                ),
                if (todas.isEmpty)
                  const VistaVacia(
                    icono: Icons.cloud_off_rounded,
                    mensaje: 'Todavía no hay calendario en la nube. Se carga '
                        'solo cuando el scraper lee la página oficial.',
                  )
                else if (visibles.isEmpty)
                  const VistaVacia(
                    icono: Icons.search_off_rounded,
                    mensaje: 'Ninguna materia coincide con la búsqueda.',
                  ),
                for (final MapEntry<String, List<MateriaOficial>> dia in dias)
                  if (dia.value.any(
                    (MateriaOficial m) => idsVisibles.contains(m.id),
                  )) ...<Widget>[
                    _EncabezadoDia(fecha: dia.key, cantidad: dia.value.length),
                    for (final MateriaOficial m in dia.value)
                      if (idsVisibles.contains(m.id))
                        _TarjetaMateria(
                          key: _llaveDe(m.id),
                          materia: m,
                          resaltada: m.id == _resaltada,
                          onTap: () => _abrir(m),
                        ),
                  ],
                BotonVerMas(
                  mostrados: mostrar,
                  total: enOrden.length,
                  onVerMas: () => setState(
                    () => _limite = siguienteLimite(mostrar, enOrden.length),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Agrupa las materias por su fecha (`AAAA-MM-DD`), respetando el orden en
/// que llegan (ya vienen ordenadas por fecha y nombre).
List<MapEntry<String, List<MateriaOficial>>> agruparPorDia(
  List<MateriaOficial> materias,
) {
  final Map<String, List<MateriaOficial>> dias =
      <String, List<MateriaOficial>>{};
  for (final MateriaOficial m in materias) {
    dias.putIfAbsent(m.fecha, () => <MateriaOficial>[]).add(m);
  }
  return dias.entries.toList();
}

/// Título de un día: "Viernes 28 de agosto de 2026", o el texto tal cual si
/// la fecha no se puede leer.
String tituloDia(String fecha) {
  final DateTime? dia = DateTime.tryParse(fecha);
  if (dia == null) {
    return fecha.isEmpty ? 'Sin fecha' : fecha;
  }
  final String larga = DateFormatter.fechaLarga(dia);
  return larga.isEmpty ? larga : larga[0].toUpperCase() + larga.substring(1);
}

class _Resumen extends StatelessWidget {
  const _Resumen({
    required this.total,
    required this.conCambios,
    required this.soloConCambios,
    required this.onSoloConCambios,
  });

  final int total;
  final int conCambios;
  final bool soloConCambios;
  final ValueChanged<bool> onSoloConCambios;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '$total materias en la nube',
                style: textos.titleSmall,
              ),
              Text(
                conCambios == 0
                    ? 'Ninguna corregida ni oculta'
                    : '$conCambios corregidas u ocultas',
                style: textos.bodySmall,
              ),
            ],
          ),
        ),
        FilterChip(
          label: const Text('Solo con cambios'),
          selected: soloConCambios,
          onSelected: onSoloConCambios,
        ),
      ],
    );
  }
}

class _EncabezadoDia extends StatelessWidget {
  const _EncabezadoDia({required this.fecha, required this.cantidad});

  final String fecha;
  final int cantidad;

  @override
  Widget build(BuildContext context) => EncabezadoGrupo(
        icono: Icons.event_rounded,
        titulo: tituloDia(fecha),
        detalle: cantidad == 1 ? '1 materia' : '$cantidad materias',
      );
}

class _TarjetaMateria extends StatelessWidget {
  const _TarjetaMateria({
    super.key,
    required this.materia,
    required this.resaltada,
    required this.onTap,
  });

  final MateriaOficial materia;
  final bool resaltada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TarjetaAdmin(
      resaltada: resaltada,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TituloTarjeta(materia.materia, tachado: materia.oculto),
          EtiquetasTarjeta(
            etiquetas: <Widget>[
              EtiquetaDato(
                  icono: Icons.school_outlined, texto: materia.carrera),
              EtiquetaDato(
                  icono: Icons.schedule_rounded, texto: materia.horario),
              EtiquetaDato(
                icono: Icons.meeting_room_outlined,
                texto: materia.salon,
              ),
              if (materia.tieneCorrecciones)
                const EtiquetaEstado(
                  texto: 'Corregida',
                  icono: Icons.edit_rounded,
                ),
              if (materia.oculto)
                const EtiquetaEstado(
                  texto: 'Oculta',
                  icono: Icons.visibility_off_outlined,
                  tono: TonoEstado.alerta,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
