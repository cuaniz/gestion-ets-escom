/// Constantes globales de la aplicación: backend configurable por entorno,
/// base de datos local, llaves de almacenamiento y parámetros oficiales del
/// proceso ETS IPN-ESCOM.
///
/// Por seguridad (RNF2), no se almacenan credenciales ni llaves API en código
/// duro dentro de este archivo.
class AppConstants {
  const AppConstants._();

  // --- Backend (API REST · HTTPS obligatorio) ---
  // Se puede configurar en tiempo de compilación con `--dart-define=API_BASE_URL=...`.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.gestionets.escom.ipn.mx/v1',
  );

  static const String endpointExamenes = '/examenes';
  static const String endpointCarreras = '/carreras';
  static const String endpointSalones = '/salones';
  static const String endpointLogin = '/auth/login';
  static const String endpointRegistro = '/auth/register';
  static const String endpointRecuperar = '/auth/recover';
  static const String endpointPerfil = '/auth/profile';

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 15);

  // --- Base de datos local (sqflite) — caché offline-first ---
  static const String databaseName = 'gestion_ets.db';
  // v2: agrega la tabla `eventos_agenda` (calendario personal del usuario).
  // v3: agrega `tipo_periodo`, `academia` e `indicaciones` a `examenes`.
  // v4: agrega la tabla `usuarios` (registro, perfil y recuperación offline).
  // v5: agrega `estado_sync` a `examenes` (cola de cambios pendientes offline).
  // v6: agrega `proyecto_url`, `guia_url` y `nota_profesor` (material del profesor).
  // v7: agrega `plan`, `periodo`, `coordinador_correo`, `salon_anterior`,
  //     `requiere_proyecto` y `requiere_correo` (calendario oficial).
  // v8: agrega `uid_nube` a `usuarios` (vínculo con Firebase Authentication).
  // v9: agrega `cambios` a `examenes` (historial de cambios oficiales, F2.1).
  static const int databaseVersion = 9;

  static const String tableExamenes = 'examenes';
  static const String tableCarreras = 'carreras';
  static const String tableSalones = 'salones';
  static const String tableFavoritos = 'favoritos';
  static const String tableEventosAgenda = 'eventos_agenda';
  static const String tableUsuarios = 'usuarios';

  // --- Shared Preferences — llaves no sensibles ---
  static const String prefUltimaSincronizacion = 'ultima_sincronizacion';
  static const String prefVersionSemilla = 'version_semilla';
  static const String prefConvocatoriaEts = 'convocatoria_ets';
  static const String prefChecklistEts = 'checklist_ets';
  static const String prefChecklistDocumentos = 'checklist_documentos';
  static const String prefGuiaTramite = 'guia_tramite';
  static const String prefSeguimientoEts = 'seguimiento_ets';
  static const String prefPerfilAlumnoEts = 'perfil_alumno_ets';
  static const String prefAnticipacionHoras = 'anticipacion_recordatorio_horas';
  static const String prefModoTema = 'preferencia_modo_tema';
  static const String prefAvisosGuardados = 'avisos_guardados';
  static const String prefNotificacionesActivas = 'preferencia_notificaciones_activas';

  // --- Datos semilla ESCOM (planes de estudio 2020) ---
  static const String versionSemilla = 'escom-2020-v16';

  // --- Notificaciones locales ---
  static const String canalRecordatoriosId = 'recordatorios_ets';
  static const String canalRecordatoriosNombre = 'Recordatorios de ETS';
  static const String canalRecordatoriosDescripcion =
      'Avisos para recordar la fecha de tus Exámenes a Título de Suficiencia';
  static const Duration anticipacionRecordatorio = Duration(hours: 24);
  static const List<int> opcionesAnticipacionHoras = <int>[2, 12, 24, 48];

  /// Recordatorios por defecto de cada examen de Mis ETS: 1 día y 2 horas
  /// antes.
  static const Set<int> anticipacionesPorDefectoHoras = <int>{24, 2};
  static const String prefAnticipacionesHoras = 'anticipaciones_recordatorio_horas';
  static const String prefAvisarAvisosNuevos = 'avisar_avisos_nuevos';
  static const String prefAvisarFechasClave = 'avisar_fechas_clave';
  static const String prefAvisosVistos = 'avisos_vistos';
  static const String prefRecordatoriosFechasClave = 'recordatorios_fechas_clave';
  static const String prefMisDocumentos = 'mis_documentos';
  static const String prefDiaExamenMostrado = 'dia_examen_mostrado';

  // --- Catálogos y reglas del dominio ETS IPN / ESCOM ---
  static const List<String> turnos = <String>['Matutino', 'Vespertino'];
  static const List<int> semestres = <int>[1, 2, 3, 4, 5, 6, 7, 8];
  static const int duracionExamenHoras = 2;
  static const double costoEtsPorDefecto = 20.0;
  static const double calificacionMinimaAprobatoria = 6.0;

  /// Preguntas predefinidas para recuperación segura de contraseña sin backend.
  static const List<String> preguntasSeguridad = <String>[
    '¿Cuál fue tu primera materia aprobada en ESCOM?',
    '¿Cuál es el nombre de tu primera mascota?',
    '¿En qué ciudad o alcaldía naciste?',
    '¿Cuál es tu libro o película favorita?',
  ];

  // --- Portales y ubicación oficial ESCOM-IPN ---
  static const String urlPortalEscom = 'https://www.escom.ipn.mx';
  static const String urlSaesEscom = 'https://www.saes.escom.ipn.mx';
  static const String urlReglamentoIpn = 'https://www.ipn.mx/normatividad/';
  static const String urlMapaEscom =
      'https://www.google.com/maps/search/?api=1&query=19.504697,-99.146589';

  // --- Soporte ---
  static const String correoSoporte = 'soporte.ets@escom.ipn.mx';
}
