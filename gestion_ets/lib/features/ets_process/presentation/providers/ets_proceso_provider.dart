import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/dependencias_providers.dart';
import '../../../../core/error/failures.dart';
import '../../../agenda/presentation/providers/respaldo_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/ets_proceso_local_datasource.dart';
import '../../domain/entities/ets_proceso_models.dart';


/// **Guía del trámite** (convocatoria, pasos y documentos). Se muestra al
/// instante la copia guardada en el teléfono y [GuiaTramiteNotifier.sincronizar]
/// la actualiza desde Firestore (`contenido/guia`).
final NotifierProvider<GuiaTramiteNotifier, GuiaTramite> guiaTramiteProvider =
    NotifierProvider<GuiaTramiteNotifier, GuiaTramite>(GuiaTramiteNotifier.new);

class GuiaTramiteNotifier extends Notifier<GuiaTramite> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  GuiaTramite build() => _local.leerGuia();

  /// Descarga la guía publicada. Sin conexión se queda con la copia.
  /// Devuelve `true` si se pudo actualizar.
  Future<bool> sincronizar() async {
    try {
      final GuiaTramite? publicada =
          await ref.read(guiaRepositoryProvider).descargar();
      if (publicada != null) {
        state = publicada;
        await _local.guardarGuia(publicada);
      }
      return true;
    } on Failure {
      return false;
    }
  }

  /// Publica la guía para todos (administrador). Lanza el `Failure` si no
  /// se pudo; en ese caso no cambia nada.
  Future<void> publicar(GuiaTramite guia) async {
    await ref.read(guiaRepositoryProvider).publicar(guia);
    state = guia;
    await _local.guardarGuia(guia);
  }

  Future<void> actualizarConvocatoria(ConvocatoriaEts convocatoria) =>
      publicar(state.copyWith(convocatoria: convocatoria));

  Future<void> restablecerConvocatoria() =>
      actualizarConvocatoria(ConvocatoriaEts.porDefecto());
}

/// Descarga la guía una vez al abrir la app (y al jalar para refrescar).
final FutureProvider<bool> sincronizacionGuiaProvider = FutureProvider<bool>(
  (Ref ref) => ref.read(guiaTramiteProvider.notifier).sincronizar(),
);

/// Convocatoria vigente (fechas, costo, indicaciones), parte de la guía.
final Provider<ConvocatoriaEts> convocatoriaEtsProvider =
    Provider<ConvocatoriaEts>(
  (Ref ref) => ref.watch(guiaTramiteProvider).convocatoria,
);

/// Documentos palomeados por el alumno (checklist personal).
final NotifierProvider<ChecklistDocumentosNotifier, Map<String, bool>>
    checklistDocumentosProvider =
    NotifierProvider<ChecklistDocumentosNotifier, Map<String, bool>>(
  ChecklistDocumentosNotifier.new,
);

class ChecklistDocumentosNotifier extends Notifier<Map<String, bool>> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  Map<String, bool> build() {
    final String? cuentaId = ref.watch(idCuentaActivaProvider);
    return cuentaId == null
        ? const <String, bool>{}
        : _local.leerChecklist(cuentaId, clave: AppConstants.prefChecklistDocumentos);
  }

  Future<void> alternar(String documentoId) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    final Map<String, bool> nuevo = Map<String, bool>.of(state)
      ..[documentoId] = !(state[documentoId] ?? false);
    state = nuevo;
    await _local.guardarChecklist(
      cuentaId,
      nuevo,
      clave: AppConstants.prefChecklistDocumentos,
    );
  }

  /// Quita todas las palomitas de los documentos.
  Future<void> reiniciar() async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    const Map<String, bool> limpio = <String, bool>{};
    state = limpio;
    await _local.guardarChecklist(
      cuentaId,
      limpio,
      clave: AppConstants.prefChecklistDocumentos,
    );
  }
}

/// Checklist interactivo de los pasos del trámite (vienen de la guía).
final NotifierProvider<ChecklistEtsNotifier, Map<String, bool>>
    checklistEtsProvider =
    NotifierProvider<ChecklistEtsNotifier, Map<String, bool>>(
  ChecklistEtsNotifier.new,
);

class ChecklistEtsNotifier extends Notifier<Map<String, bool>> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  Map<String, bool> build() {
    final String? cuentaId = ref.watch(idCuentaActivaProvider);
    return cuentaId == null
        ? const <String, bool>{}
        : _local.leerChecklist(cuentaId);
  }

  Future<void> alternar(String pasoId) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    final Map<String, bool> nuevo = Map<String, bool>.of(state);
    nuevo[pasoId] = !(nuevo[pasoId] ?? false);
    state = nuevo;
    await _local.guardarChecklist(cuentaId, nuevo);
  }

  Future<void> reiniciar() async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    const Map<String, bool> limpio = <String, bool>{};
    state = limpio;
    await _local.guardarChecklist(cuentaId, limpio);
  }
}

/// Seguimiento individual por examen agregado (paso del trámite, comprobante
/// impreso, folio SAES y calificación obtenida).
final NotifierProvider<SeguimientoEtsNotifier, Map<String, SeguimientoExamen>>
    seguimientoEtsProvider =
    NotifierProvider<SeguimientoEtsNotifier, Map<String, SeguimientoExamen>>(
  SeguimientoEtsNotifier.new,
);

class SeguimientoEtsNotifier extends Notifier<Map<String, SeguimientoExamen>> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  Map<String, SeguimientoExamen> build() {
    final String? cuentaId = ref.watch(idCuentaActivaProvider);
    return cuentaId == null
        ? const <String, SeguimientoExamen>{}
        : _local.leerSeguimientos(cuentaId);
  }

  SeguimientoExamen paraExamen(String examenId) =>
      state[examenId] ?? SeguimientoExamen(examenId: examenId);

  Future<void> guardar(SeguimientoExamen seguimiento) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    final Map<String, SeguimientoExamen> nuevo =
        Map<String, SeguimientoExamen>.of(state);
    nuevo[seguimiento.examenId] =
        conResultado(state[seguimiento.examenId], seguimiento);
    state = nuevo;
    await _local.guardarSeguimientos(cuentaId, nuevo);
    ref.read(respaldoMisEtsProvider).subirCambios();
  }

  Future<void> eliminar(String examenId) async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null || !state.containsKey(examenId)) {
      return;
    }
    final Map<String, SeguimientoExamen> nuevo =
        Map<String, SeguimientoExamen>.of(state)..remove(examenId);
    state = nuevo;
    await _local.guardarSeguimientos(cuentaId, nuevo);
    ref.read(respaldoMisEtsProvider).subirCambios();
  }

  Future<void> limpiarTodo() async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    state = <String, SeguimientoExamen>{};
    await _local.guardarSeguimientos(cuentaId, state);
    ref.read(respaldoMisEtsProvider).subirCambios();
  }
}

/// Datos opcionales del estudiante (nombre y boleta de 10 dígitos).
final NotifierProvider<PerfilAlumnoNotifier, PerfilAlumnoEts>
    perfilAlumnoProvider =
    NotifierProvider<PerfilAlumnoNotifier, PerfilAlumnoEts>(
  PerfilAlumnoNotifier.new,
);

class PerfilAlumnoNotifier extends Notifier<PerfilAlumnoEts> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  PerfilAlumnoEts build() => _local.leerPerfilAlumno();

  Future<void> guardar(PerfilAlumnoEts perfil) async {
    state = perfil;
    await _local.guardarPerfilAlumno(perfil);
  }
}

/// Con cuántas horas de anticipación se recuerda cada examen de Mis ETS
/// (varias a la vez; por defecto 1 día y 2 horas).
final NotifierProvider<AnticipacionesRecordatorioNotifier, Set<int>>
    anticipacionesRecordatorioProvider =
    NotifierProvider<AnticipacionesRecordatorioNotifier, Set<int>>(
  AnticipacionesRecordatorioNotifier.new,
);

class AnticipacionesRecordatorioNotifier extends Notifier<Set<int>> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  Set<int> build() => _local.leerAnticipaciones();

  /// Activa o quita una anticipación. Siempre queda al menos una.
  Future<void> alternar(int horas) async {
    final Set<int> nuevo = Set<int>.of(state);
    if (!nuevo.remove(horas)) {
      nuevo.add(horas);
    }
    if (nuevo.isEmpty) {
      return;
    }
    state = nuevo;
    await _local.guardarAnticipaciones(nuevo);
  }
}

/// Preferencias de qué avisos recibir (además de los de los exámenes).
enum TipoAvisoLocal {
  avisosNuevos(AppConstants.prefAvisarAvisosNuevos),
  fechasClave(AppConstants.prefAvisarFechasClave);

  const TipoAvisoLocal(this.clave);

  final String clave;
}

final NotifierProvider<PreferenciasAvisosNotifier, Set<TipoAvisoLocal>>
    preferenciasAvisosProvider =
    NotifierProvider<PreferenciasAvisosNotifier, Set<TipoAvisoLocal>>(
  PreferenciasAvisosNotifier.new,
);

/// Tipos de aviso activos (por defecto, todos).
class PreferenciasAvisosNotifier extends Notifier<Set<TipoAvisoLocal>> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  Set<TipoAvisoLocal> build() => <TipoAvisoLocal>{
        for (final TipoAvisoLocal t in TipoAvisoLocal.values)
          if (_local.leerPreferencia(t.clave)) t,
      };

  Future<void> cambiar(TipoAvisoLocal tipo, bool activo) async {
    state = <TipoAvisoLocal>{...state.where((TipoAvisoLocal t) => t != tipo), if (activo) tipo};
    await _local.guardarPreferencia(tipo.clave, activo);
  }
}

/// Preferencia global de tema visual (Sistema / Claro / Oscuro).
final NotifierProvider<TemaModoNotifier, ThemeMode> temaModoProvider =
    NotifierProvider<TemaModoNotifier, ThemeMode>(TemaModoNotifier.new);

class TemaModoNotifier extends Notifier<ThemeMode> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  ThemeMode build() => _local.leerModoTema();

  Future<void> seleccionar(ThemeMode modo) async {
    state = modo;
    await _local.guardarModoTema(modo);
  }
}

/// Preferencia global para habilitar/pausar recordatorios locales de ETS.
final NotifierProvider<NotificacionesActivasNotifier, bool>
    notificacionesActivasProvider =
    NotifierProvider<NotificacionesActivasNotifier, bool>(
  NotificacionesActivasNotifier.new,
);

class NotificacionesActivasNotifier extends Notifier<bool> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  bool build() => _local.leerNotificacionesActivas();

  Future<void> cambiar(bool activas) async {
    state = activas;
    await _local.guardarNotificacionesActivas(activas);
  }
}

/// Al capturar la calificación por primera vez el estado pasa solo a
/// "Con resultado". Después el alumno puede cambiar el estado a mano.
SeguimientoExamen conResultado(
  SeguimientoExamen? anterior,
  SeguimientoExamen nuevo,
) {
  final bool calificacionNueva =
      nuevo.calificacion != null && anterior?.calificacion == null;
  return calificacionNueva && nuevo.paso != PasoTramiteEts.resultado
      ? nuevo.copyWith(paso: PasoTramiteEts.resultado)
      : nuevo;
}
