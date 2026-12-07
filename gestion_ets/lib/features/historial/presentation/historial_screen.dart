import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/failures.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/launcher_helper.dart';
import '../../../core/widgets/admin_ui.dart';
import '../../../core/widgets/boton_ver_mas.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../dashboard/domain/estadisticas_dashboard.dart'
    show ConteoPorEtiqueta;
import '../../dashboard/presentation/widgets/barra_estadistica.dart';
import '../../exams/domain/entities/examen.dart';
import '../../periodos/domain/entities/periodo_ets.dart';
import '../domain/estadisticas_periodo.dart';
import 'historial_provider.dart';

/// **Historial de ETS** (F2.5): calendarios de periodos pasados y
/// estadísticas (materias por periodo, coordinadores frecuentes y materias
/// que piden proyecto). La ven todos, también los invitados. Necesita
/// internet porque lee de Firestore.
class HistorialScreen extends ConsumerStatefulWidget {
  const HistorialScreen({super.key});

  @override
  ConsumerState<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends ConsumerState<HistorialScreen> {
  String? _periodoId;
  String _filtro = '';

  /// Cuántas materias del calendario se ven ("Ver más").
  int _limite = tamanoPagina;

  /// Al entrar se muestra el periodo vigente (o el más reciente).
  String _elegido(List<PeriodoEts> periodos) {
    if (_periodoId != null &&
        periodos.any((PeriodoEts p) => p.id == _periodoId)) {
      return _periodoId!;
    }
    return periodos
        .firstWhere((PeriodoEts p) => p.vigente, orElse: () => periodos.first)
        .id;
  }

  Future<void> _refrescar() async {
    ref.invalidate(periodosHistorialProvider);
    if (_periodoId != null) {
      ref.invalidate(examenesHistorialProvider(_periodoId!));
    }
    await ref.read(periodosHistorialProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<PeriodoEts>> periodos =
        ref.watch(periodosHistorialProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Historial de ETS')),
      body: periodos.when(
        loading: () => const LoadingView(mensaje: 'Cargando periodos…'),
        error: (Object e, StackTrace _) => ErrorView(
          mensaje:
              e is Failure ? e.message : 'No fue posible cargar el historial',
          onReintentar: () => ref.invalidate(periodosHistorialProvider),
        ),
        data: (List<PeriodoEts> lista) {
          final List<PeriodoEts> conDatos =
              lista.where((PeriodoEts p) => p.tieneExamenes).toList();
          if (conDatos.isEmpty) {
            return const Center(
              child: VistaVacia(
                icono: Icons.history_rounded,
                mensaje: 'Todavía no hay calendarios guardados.',
              ),
            );
          }
          final String id = _elegido(conDatos);
          return _ContenidoPeriodo(
            periodos: conDatos,
            periodoId: id,
            filtro: _filtro,
            onRefrescar: _refrescar,
            limite: _limite,
            onVerMas: (int nuevo) => setState(() => _limite = nuevo),
            onPeriodo: (String nuevo) => setState(() {
              _periodoId = nuevo;
              _filtro = '';
              _limite = tamanoPagina;
            }),
            onFiltro: (String t) => setState(() {
              _filtro = t;
              _limite = tamanoPagina;
            }),
          );
        },
      ),
    );
  }
}

/// Una materia de un día con todos sus horarios (la página oficial da uno
/// por turno; antes cada horario salía como una fila repetida).
class MateriaDelDia {
  MateriaDelDia(this.horarios);

  final List<Examen> horarios;

  Examen get primero => horarios.first;
}

/// Agrupa los exámenes por día y, dentro del día, por materia (nombre,
/// carrera y plan), respetando el orden en que llegan.
List<MapEntry<DateTime, List<MateriaDelDia>>> agruparPorDiaYMateria(
  List<Examen> examenes,
) {
  final Map<DateTime, Map<String, MateriaDelDia>> dias =
      <DateTime, Map<String, MateriaDelDia>>{};
  for (final Examen e in examenes) {
    final DateTime dia = DateTime(e.fecha.year, e.fecha.month, e.fecha.day);
    final String clave = '${e.unidadAprendizaje}|${e.carreraId}|${e.plan}';
    final Map<String, MateriaDelDia> materias =
        dias.putIfAbsent(dia, () => <String, MateriaDelDia>{});
    materias
        .putIfAbsent(clave, () => MateriaDelDia(<Examen>[]))
        .horarios
        .add(e);
  }
  final List<DateTime> orden = dias.keys.toList()..sort();
  return <MapEntry<DateTime, List<MateriaDelDia>>>[
    for (final DateTime d in orden)
      MapEntry<DateTime, List<MateriaDelDia>>(
        d,
        dias[d]!.values.toList()
          ..sort(
            (MateriaDelDia a, MateriaDelDia b) => a.primero.unidadAprendizaje
                .compareTo(b.primero.unidadAprendizaje),
          ),
      ),
  ];
}

String _capitalizar(String t) =>
    t.isEmpty ? t : '${t[0].toUpperCase()}${t.substring(1)}';

String _rangoHora(Examen e) {
  final DateTime fin =
      e.fecha.add(const Duration(hours: AppConstants.duracionExamenHoras));
  return '${DateFormatter.hora(e.fecha)}–${DateFormatter.hora(fin)}';
}

class _ContenidoPeriodo extends ConsumerWidget {
  const _ContenidoPeriodo({
    required this.periodos,
    required this.periodoId,
    required this.filtro,
    required this.onPeriodo,
    required this.onFiltro,
    required this.onRefrescar,
    required this.limite,
    required this.onVerMas,
  });

  final int limite;
  final ValueChanged<int> onVerMas;

  final List<PeriodoEts> periodos;
  final String periodoId;
  final String filtro;
  final ValueChanged<String> onPeriodo;
  final ValueChanged<String> onFiltro;
  final Future<void> Function() onRefrescar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Examen>> examenes =
        ref.watch(examenesHistorialProvider(periodoId));
    final PeriodoEts periodo =
        periodos.firstWhere((PeriodoEts p) => p.id == periodoId);

    return DefaultTabController(
      length: 2,
      child: Column(
        children: <Widget>[
          _SelectorPeriodo(
            periodos: periodos,
            periodo: periodo,
            onPeriodo: onPeriodo,
          ),
          // Colores propios: el tema pinta las pestañas en blanco (están
          // pensadas para ir sobre la barra azul) y aquí van sobre fondo claro.
          TabBar(
            labelColor: Theme.of(context).colorScheme.primary,
            unselectedLabelColor:
                Theme.of(context).colorScheme.onSurfaceVariant,
            indicatorColor: Theme.of(context).colorScheme.primary,
            dividerColor: Theme.of(context).colorScheme.outlineVariant,
            tabs: const <Widget>[
              Tab(icon: Icon(Icons.event_note_outlined), text: 'Calendario'),
              Tab(icon: Icon(Icons.insights_outlined), text: 'Estadísticas'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                RefreshIndicator(
                  onRefresh: onRefrescar,
                  child: _TabCalendario(
                    examenes: examenes,
                    periodoId: periodoId,
                    filtro: filtro,
                    onFiltro: onFiltro,
                    limite: limite,
                    onVerMas: onVerMas,
                  ),
                ),
                RefreshIndicator(
                  onRefresh: onRefrescar,
                  child: _TabEstadisticas(
                    examenes: examenes,
                    periodos: periodos,
                    periodoId: periodoId,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Selector del periodo con sus etiquetas (tipo, vigente, materias).
class _SelectorPeriodo extends StatelessWidget {
  const _SelectorPeriodo({
    required this.periodos,
    required this.periodo,
    required this.onPeriodo,
  });

  final List<PeriodoEts> periodos;
  final PeriodoEts periodo;
  final ValueChanged<String> onPeriodo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DropdownButtonFormField<String>(
            key: const ValueKey<String>('selector-periodo'),
            initialValue: periodo.id,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Periodo',
              prefixIcon: Icon(Icons.date_range_outlined),
            ),
            items: <DropdownMenuItem<String>>[
              for (final PeriodoEts p in periodos)
                DropdownMenuItem<String>(
                  value: p.id,
                  child: Text(p.nombre, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (String? v) {
              if (v != null) onPeriodo(v);
            },
          ),
          EtiquetasTarjeta(
            etiquetas: <Widget>[
              if (periodo.vigente)
                const EtiquetaEstado(
                  texto: 'Vigente',
                  icono: Icons.check_circle_outline_rounded,
                ),
              EtiquetaDato(
                icono: Icons.category_outlined,
                texto: periodo.tipoPeriodo.etiqueta,
              ),
              EtiquetaDato(
                icono: Icons.menu_book_outlined,
                texto: '${periodo.totalMaterias} materias en la página',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Carga o error del periodo dentro de una pestaña (deja deslizar para
/// reintentar).
Widget? _estadoCarga(
  BuildContext context,
  WidgetRef ref,
  AsyncValue<List<Examen>> examenes,
  String periodoId,
) {
  if (examenes.hasValue) {
    return null;
  }
  if (examenes.hasError) {
    return ErrorView(
      mensaje: examenes.error is Failure
          ? (examenes.error! as Failure).message
          : 'No fue posible cargar el periodo',
      onReintentar: () => ref.invalidate(examenesHistorialProvider(periodoId)),
    );
  }
  return const Padding(
    padding: EdgeInsets.symmetric(vertical: 32),
    child: LoadingView(mensaje: 'Descargando el periodo…'),
  );
}

class _TabCalendario extends ConsumerWidget {
  const _TabCalendario({
    required this.examenes,
    required this.periodoId,
    required this.filtro,
    required this.onFiltro,
    required this.limite,
    required this.onVerMas,
  });

  final AsyncValue<List<Examen>> examenes;
  final String periodoId;
  final String filtro;
  final ValueChanged<String> onFiltro;
  final int limite;
  final ValueChanged<int> onVerMas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Widget? estado = _estadoCarga(context, ref, examenes, periodoId);
    final List<Widget> filas = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: TextField(
          key: ValueKey<String>('filtro-$periodoId'),
          onChanged: onFiltro,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Buscar materia',
          ),
        ),
      ),
    ];
    if (estado != null) {
      filas.add(estado);
    } else {
      final List<MapEntry<DateTime, List<MateriaDelDia>>> dias =
          agruparPorDiaYMateria(filtrarPorMateria(examenes.value!, filtro));
      if (dias.isEmpty) {
        filas.add(const VistaVacia(
          icono: Icons.search_off_rounded,
          mensaje: 'Ninguna materia coincide.',
        ));
      }
      final int total = dias.fold<int>(
        0,
        (int suma, MapEntry<DateTime, List<MateriaDelDia>> d) =>
            suma + d.value.length,
      );
      final int mostrar = limite.clamp(0, total);
      int restantes = mostrar;
      for (final MapEntry<DateTime, List<MateriaDelDia>> dia in dias) {
        if (restantes <= 0) break;
        filas.add(EncabezadoGrupo(
          icono: Icons.event_rounded,
          titulo: _capitalizar(DateFormatter.fechaLarga(dia.key)),
          detalle: dia.value.length == 1
              ? '1 materia'
              : '${dia.value.length} materias',
        ));
        for (final MateriaDelDia m in dia.value.take(restantes)) {
          filas.add(_TarjetaMateria(materia: m));
        }
        restantes -= dia.value.length;
      }
      filas.add(BotonVerMas(
        mostrados: mostrar,
        total: total,
        onVerMas: () => onVerMas(siguienteLimite(mostrar, total)),
      ));
    }
    // ListView.builder: el periodo real tiene cientos de filas.
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 28),
      itemCount: filas.length,
      itemBuilder: (BuildContext context, int i) => filas[i],
    );
  }
}

class _TarjetaMateria extends StatelessWidget {
  const _TarjetaMateria({required this.materia});

  final MateriaDelDia materia;

  @override
  Widget build(BuildContext context) {
    final Examen e = materia.primero;
    final bool pideProyecto = materia.horarios
        .any((Examen h) => h.requiereProyecto ?? h.tieneProyecto);
    return TarjetaAdmin(
      onTap: () => _verDetalle(context, materia),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TituloTarjeta(e.unidadAprendizaje),
          EtiquetasTarjeta(
            etiquetas: <Widget>[
              EtiquetaDato(
                icono: Icons.school_outlined,
                texto: e.carreraId.toUpperCase(),
              ),
              EtiquetaDato(
                icono: Icons.schedule_rounded,
                texto: materia.horarios.map(_rangoHora).join(' y '),
              ),
              EtiquetaDato(
                icono: Icons.meeting_room_outlined,
                texto: e.salonNombre,
              ),
              EtiquetaDato(
                icono: Icons.person_outline_rounded,
                texto: e.profesorEvaluador,
              ),
              if (pideProyecto)
                const EtiquetaEstado(
                  texto: 'Pidió proyecto',
                  icono: Icons.assignment_outlined,
                  tono: TonoEstado.neutro,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TabEstadisticas extends ConsumerWidget {
  const _TabEstadisticas({
    required this.examenes,
    required this.periodos,
    required this.periodoId,
  });

  final AsyncValue<List<Examen>> examenes;
  final List<PeriodoEts> periodos;
  final String periodoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final Widget? estado = _estadoCarga(context, ref, examenes, periodoId);
    final EstadisticasPeriodo? est = examenes.hasValue
        ? EstadisticasPeriodo.calcular(examenes.value!)
        : null;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: <Widget>[
        if (est != null) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _Cifra(
                  valor: est.materias.length,
                  etiqueta: 'materias',
                  icono: Icons.menu_book_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Cifra(
                  valor: est.totalHorarios,
                  etiqueta: 'horarios',
                  icono: Icons.schedule_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _Cifra(
                  valor: est.conProyecto.length,
                  etiqueta: 'piden proyecto',
                  icono: Icons.assignment_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Cifra(
                  valor: est.totalPidenCorreo,
                  etiqueta: 'piden correo',
                  icono: Icons.mail_outline_rounded,
                ),
              ),
            ],
          ),
        ] else if (estado != null)
          estado,
        SeccionFormulario(
          icono: Icons.date_range_outlined,
          titulo: 'Materias por periodo',
          children: <Widget>[
            const SizedBox(height: 8),
            _barras(
              <ConteoPorEtiqueta>[
                for (final PeriodoEts p in periodos.take(8))
                  ConteoPorEtiqueta(etiqueta: p.nombre, total: p.totalMaterias),
              ],
              esquema.primary,
            ),
          ],
        ),
        if (est != null) ...<Widget>[
          SeccionFormulario(
            icono: Icons.school_outlined,
            titulo: 'Materias por carrera',
            children: <Widget>[
              const SizedBox(height: 8),
              _barras(est.materiasPorCarrera, esquema.tertiary),
            ],
          ),
          SeccionFormulario(
            icono: Icons.people_outline_rounded,
            titulo: 'Coordinadores frecuentes',
            descripcion: 'Con más materias a su cargo en este periodo',
            children: <Widget>[
              const SizedBox(height: 8),
              _barras(est.coordinadoresFrecuentes, esquema.secondary),
            ],
          ),
          SeccionFormulario(
            icono: Icons.assignment_outlined,
            titulo: 'Materias que piden proyecto (${est.conProyecto.length})',
            children: <Widget>[
              const SizedBox(height: 4),
              if (est.conProyecto.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text('Ninguna en este periodo.'),
                )
              else
                for (final MateriaDelPeriodo m in est.conProyecto)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.materia),
                    subtitle: Text(
                      m.coordinador.isEmpty
                          ? m.carreraId
                          : '${m.carreraId} · ${m.coordinador}',
                    ),
                  ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _barras(List<ConteoPorEtiqueta> conteos, Color color) {
    if (conteos.isEmpty) {
      return const Text('Sin datos');
    }
    final int maximo = conteos
        .map((ConteoPorEtiqueta c) => c.total)
        .reduce((int a, int b) => a > b ? a : b);
    return Column(
      children: <Widget>[
        for (final ConteoPorEtiqueta c in conteos)
          BarraEstadistica(conteo: c, maximo: maximo, color: color),
      ],
    );
  }
}

/// Cifra grande con su etiqueta ("173 materias").
class _Cifra extends StatelessWidget {
  const _Cifra({
    required this.valor,
    required this.etiqueta,
    required this.icono,
  });

  final int valor;
  final String etiqueta;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final ColorScheme esquema = Theme.of(context).colorScheme;
    final TextTheme textos = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: esquema.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Icon(icono, color: esquema.onPrimaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$valor',
                  style: textos.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: esquema.onPrimaryContainer,
                  ),
                ),
                Text(
                  etiqueta,
                  style: textos.bodySmall?.copyWith(
                    color: esquema.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void _verDetalle(BuildContext context, MateriaDelDia materia) {
  final Examen e = materia.primero;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext c) {
      final TextTheme textos = Theme.of(c).textTheme;
      final ColorScheme esquema = Theme.of(c).colorScheme;
      Widget fila(IconData icono, String texto) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(icono, size: 20, color: esquema.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(texto)),
              ],
            ),
          );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                e.unidadAprendizaje,
                style: textos.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              EtiquetasTarjeta(
                etiquetas: <Widget>[
                  EtiquetaDato(
                    icono: Icons.school_outlined,
                    texto: e.carreraNombre,
                  ),
                  EtiquetaDato(
                    icono: Icons.description_outlined,
                    texto: e.plan.isEmpty ? '' : 'Plan ${e.plan}',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              fila(
                Icons.event_rounded,
                _capitalizar(DateFormatter.fechaLarga(e.fecha)),
              ),
              for (final Examen h in materia.horarios)
                fila(
                  Icons.schedule_rounded,
                  '${h.turno.etiqueta} · ${_rangoHora(h)} · Salón ${h.salonNombre}',
                ),
              if (e.profesorEvaluador.isNotEmpty)
                fila(Icons.person_outline_rounded,
                    'Coordinador: ${e.profesorEvaluador}'),
              if (e.coordinadorCorreo.isNotEmpty)
                fila(Icons.mail_outline_rounded, e.coordinadorCorreo),
              if (e.tieneNota)
                SeccionFormulario(
                  icono: Icons.sticky_note_2_outlined,
                  titulo: 'Nota del profesor',
                  children: <Widget>[
                    const SizedBox(height: 6),
                    Text(e.notaProfesor),
                  ],
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  if (e.tieneProyecto)
                    OutlinedButton.icon(
                      onPressed: () => _abrir(c, e.proyectoUrl),
                      icon: const Icon(Icons.assignment_outlined),
                      label: const Text('Proyecto'),
                    ),
                  if (e.tieneGuia)
                    OutlinedButton.icon(
                      onPressed: () => _abrir(c, e.guiaUrl),
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('Guía'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _abrir(BuildContext context, String url) async {
  try {
    await LauncherHelper.abrirUrl(url);
  } on Failure catch (f) {
    if (context.mounted) {
      mostrarErrorEnSnackbar(context, f);
    }
  }
}
