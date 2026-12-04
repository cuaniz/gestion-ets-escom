import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/agenda/data/respaldo_firestore_repository.dart';
import '../../features/agenda/domain/respaldo_mis_ets.dart';
import '../../features/auth/data/datasources/auth_local_datasource.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/actualizar_perfil_usecase.dart';
import '../../features/auth/domain/usecases/login_usecase.dart';
import '../../features/auth/domain/usecases/recuperar_contrasena_usecase.dart';
import '../../features/auth/domain/usecases/registrar_usuario_usecase.dart';
import '../../features/avisos/data/avisos_cache.dart';
import '../../features/avisos/domain/repositories/avisos_repository.dart';
import '../../features/avisos/domain/usecases/obtener_avisos_usecase.dart';
import '../../features/bitacora/domain/registro_bitacora.dart';
import '../../features/catalogs/domain/repositories/catalogo_repository.dart';
import '../../features/ets_process/data/ets_proceso_local_datasource.dart';
import '../../features/ets_process/data/guia_repository.dart';
import '../../features/exams/domain/repositories/calendario_admin_repository.dart';
import '../../features/exams/domain/repositories/examen_repository.dart';
import '../../features/exams/domain/usecases/buscar_examenes_usecase.dart';
import '../../features/export/domain/calendario_telefono_service.dart';
import '../../features/grupos/data/grupos_firestore_repository.dart';
import '../../features/grupos/domain/grupo_estudio.dart';
import '../../features/periodos/domain/repositories/periodos_repository.dart';
import '../../features/tips/data/tips_firestore_repository.dart';
import '../../features/tips/domain/tip.dart';
import '../../features/tutor/data/tutor_datos.dart';
import '../../features/tutor/domain/tutor.dart';
import '../../features/notifications/domain/notificacion_service.dart';
import '../media/media_picker_service.dart';
import '../security/jwt_token_service.dart';
import 'injection_container.dart';

/// Puente entre `get_it` y Riverpod.
///
/// - `get_it` ([sl]) es la **raíz de composición**: construye una sola vez
///   cada servicio, datasource, repositorio y caso de uso al arrancar
///   (`inicializarDependencias`).
/// - Riverpod es la **única** forma en que la capa de presentación obtiene
///   esas dependencias: los providers y las pantallas usan
///   `ref.watch(...)`/`ref.read(...)` sobre los providers de este archivo y
///   nunca llaman a `sl<...>()` directamente.
///
/// Así, en las pruebas basta con `ProviderScope(overrides: [...])` para
/// sustituir cualquier dependencia por un doble de prueba.

// --- Núcleo ---
final Provider<SharedPreferences> preferenciasProvider =
    Provider<SharedPreferences>((Ref ref) => sl<SharedPreferences>());

final Provider<JwtTokenService> jwtTokenServiceProvider =
    Provider<JwtTokenService>((Ref ref) => sl<JwtTokenService>());

final Provider<MediaPickerService> mediaPickerServiceProvider =
    Provider<MediaPickerService>((Ref ref) => sl<MediaPickerService>());

final Provider<NotificacionService> notificacionServiceProvider =
    Provider<NotificacionService>((Ref ref) => sl<NotificacionService>());

final Provider<CalendarioTelefonoService> calendarioTelefonoServiceProvider =
    Provider<CalendarioTelefonoService>(
  (Ref ref) => sl<CalendarioTelefonoService>(),
);

// --- Auth ---
final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>((Ref ref) => sl<AuthRepository>());

final Provider<AuthLocalDataSource> authLocalDataSourceProvider =
    Provider<AuthLocalDataSource>((Ref ref) => sl<AuthLocalDataSource>());

final Provider<UsuariosLocalStore> usuariosLocalStoreProvider =
    Provider<UsuariosLocalStore>((Ref ref) => sl<UsuariosLocalStore>());

final Provider<LoginUseCase> loginUseCaseProvider =
    Provider<LoginUseCase>((Ref ref) => sl<LoginUseCase>());

final Provider<RegistrarUsuarioUseCase> registrarUsuarioUseCaseProvider =
    Provider<RegistrarUsuarioUseCase>((Ref ref) => sl<RegistrarUsuarioUseCase>());

final Provider<RecuperarContrasenaUseCase> recuperarContrasenaUseCaseProvider =
    Provider<RecuperarContrasenaUseCase>(
  (Ref ref) => sl<RecuperarContrasenaUseCase>(),
);

final Provider<ActualizarPerfilUseCase> actualizarPerfilUseCaseProvider =
    Provider<ActualizarPerfilUseCase>((Ref ref) => sl<ActualizarPerfilUseCase>());

// --- Exámenes y catálogos ---
final Provider<ExamenRepository> examenRepositoryProvider =
    Provider<ExamenRepository>((Ref ref) => sl<ExamenRepository>());

final Provider<BuscarExamenesUseCase> buscarExamenesUseCaseProvider =
    Provider<BuscarExamenesUseCase>(
  (Ref ref) => BuscarExamenesUseCase(ref.watch(examenRepositoryProvider)),
);

final Provider<CalendarioAdminRepository> calendarioAdminRepositoryProvider =
    Provider<CalendarioAdminRepository>(
  (Ref ref) => sl<CalendarioAdminRepository>(),
);

final Provider<PeriodosRepository> periodosRepositoryProvider =
    Provider<PeriodosRepository>((Ref ref) => sl<PeriodosRepository>());

final Provider<AvisosRepository> avisosRepositoryProvider =
    Provider<AvisosRepository>((Ref ref) => sl<AvisosRepository>());

final Provider<ObtenerAvisosUseCase> obtenerAvisosUseCaseProvider =
    Provider<ObtenerAvisosUseCase>(
  (Ref ref) => ObtenerAvisosUseCase(
    repositorio: ref.watch(avisosRepositoryProvider),
    cache: AvisosCachePreferencias(ref.watch(preferenciasProvider)),
  ),
);

final Provider<BitacoraRepository> bitacoraRepositoryProvider =
    Provider<BitacoraRepository>((Ref ref) => sl<BitacoraRepository>());

final Provider<CatalogoRepository> catalogoRepositoryProvider =
    Provider<CatalogoRepository>((Ref ref) => sl<CatalogoRepository>());

// --- Respaldo de Mis ETS en la nube ---
final Provider<RespaldoRepository> respaldoRepositoryProvider =
    Provider<RespaldoRepository>((Ref ref) => RespaldoFirestoreRepository());

// --- Tips por materia (F3.1) ---
final Provider<TipsRepository> tipsRepositoryProvider =
    Provider<TipsRepository>((Ref ref) => TipsFirestoreRepository());

// --- Grupos de estudio (F3.2) ---
final Provider<GruposRepository> gruposRepositoryProvider =
    Provider<GruposRepository>((Ref ref) => GruposFirestoreRepository());

// --- Tutor con IA (F3.4) ---
final Provider<GuiasRepository> guiasRepositoryProvider =
    Provider<GuiasRepository>((Ref ref) => GuiasFirestoreRepository());

final Provider<ClienteIa> clienteIaProvider =
    Provider<ClienteIa>((Ref ref) => ClienteDeepSeek());

final Provider<UsoTutorStore> usoTutorStoreProvider = Provider<UsoTutorStore>(
  (Ref ref) => UsoTutorPreferencias(ref.watch(preferenciasProvider)),
);

// --- Trámite ETS ---
final Provider<GuiaRepository> guiaRepositoryProvider =
    Provider<GuiaRepository>((Ref ref) => GuiaFirestoreRepository());

final Provider<EtsProcesoLocalDataSource> etsProcesoLocalDataSourceProvider =
    Provider<EtsProcesoLocalDataSource>(
  (Ref ref) => EtsProcesoLocalDataSource(ref.watch(preferenciasProvider)),
);
