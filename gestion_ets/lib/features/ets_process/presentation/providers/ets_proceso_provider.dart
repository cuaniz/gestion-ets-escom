import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/dependencias_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/ets_proceso_local_datasource.dart';
import '../../domain/entities/ets_proceso_models.dart';


/// Convocatoria vigente de ETS en ESCOM-IPN (editable desde el módulo admin).
final NotifierProvider<ConvocatoriaEtsNotifier, ConvocatoriaEts>
    convocatoriaEtsProvider =
    NotifierProvider<ConvocatoriaEtsNotifier, ConvocatoriaEts>(
  ConvocatoriaEtsNotifier.new,
);

class ConvocatoriaEtsNotifier extends Notifier<ConvocatoriaEts> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  ConvocatoriaEts build() => _local.leerConvocatoria();

  Future<void> actualizar(ConvocatoriaEts nueva) async {
    state = nueva;
    await _local.guardarConvocatoria(nueva);
  }

  Future<void> restablecer() async {
    state = ConvocatoriaEts.porDefecto();
    await _local.restablecerConvocatoria();
  }
}

/// Checklist interactivo de los 5 pasos oficiales para tramitar un ETS del IPN.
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
    final Map<String, bool> limpio = <String, bool>{
      for (final PasoChecklistInfo paso in ChecklistOficialEts.pasos) paso.id: false,
    };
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
    nuevo[seguimiento.examenId] = seguimiento;
    state = nuevo;
    await _local.guardarSeguimientos(cuentaId, nuevo);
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
  }

  Future<void> limpiarTodo() async {
    final String? cuentaId = ref.read(idCuentaActivaProvider);
    if (cuentaId == null) return;
    state = <String, SeguimientoExamen>{};
    await _local.guardarSeguimientos(cuentaId, state);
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

/// Preferencia de cuántas horas antes del ETS programar el recordatorio local.
final NotifierProvider<AnticipacionRecordatorioNotifier, int>
    anticipacionRecordatorioProvider =
    NotifierProvider<AnticipacionRecordatorioNotifier, int>(
  AnticipacionRecordatorioNotifier.new,
);

class AnticipacionRecordatorioNotifier extends Notifier<int> {
  EtsProcesoLocalDataSource get _local =>
      ref.read(etsProcesoLocalDataSourceProvider);

  @override
  int build() => _local.leerAnticipacionHoras();

  Future<void> seleccionarHoras(int horas) async {
    state = horas;
    await _local.guardarAnticipacionHoras(horas);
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

