import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/data/datasources/auth_local_datasource.dart';
import '../../features/auth/data/datasources/auth_remote_datasource.dart';
import '../../features/auth/data/datasources/firebase_auth_remote_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/actualizar_perfil_usecase.dart';
import '../../features/auth/domain/usecases/login_usecase.dart';
import '../../features/auth/domain/usecases/recuperar_contrasena_usecase.dart';
import '../../features/auth/domain/usecases/registrar_usuario_usecase.dart';
import '../../features/avisos/data/avisos_repository_impl.dart';
import '../../features/avisos/domain/repositories/avisos_repository.dart';
import '../../features/bitacora/data/bitacora_repository_impl.dart';
import '../../features/bitacora/domain/registro_bitacora.dart';
import '../../features/catalogs/data/datasources/catalogo_local_datasource.dart';
import '../../features/catalogs/data/datasources/catalogo_remote_datasource.dart';
import '../../features/catalogs/data/repositories/catalogo_repository_impl.dart';
import '../../features/catalogs/domain/repositories/catalogo_repository.dart';
import '../../features/exams/data/datasources/calendario_firestore_datasource.dart';
import '../../features/exams/data/datasources/examen_local_datasource.dart';
import '../../features/exams/data/datasources/examen_remote_datasource.dart';
import '../../features/exams/data/repositories/calendario_admin_repository_impl.dart';
import '../../features/exams/data/repositories/examen_repository_impl.dart';
import '../../features/exams/domain/repositories/calendario_admin_repository.dart';
import '../../features/exams/domain/repositories/examen_repository.dart';
import '../../features/export/domain/calendario_telefono_service.dart';
import '../../features/periodos/data/periodos_repository_impl.dart';
import '../../features/periodos/domain/repositories/periodos_repository.dart';
import '../../features/notifications/domain/notificacion_service.dart';
import '../local/app_database.dart';
import '../local/seed/sembrador_datos.dart';
import '../media/media_picker_service.dart';
import '../network/api_client.dart';
import '../security/jwt_token_service.dart';
import '../security/secure_storage_service.dart';

/// Contenedor de inyección de dependencias (`get_it`).
///
/// Es la **raíz de composición**: construye una sola vez los servicios,
/// datasources, repositorios y casos de uso. La capa de presentación no lo
/// usa directamente: accede a estas piezas mediante los providers de
/// `dependencias_providers.dart`, que se pueden sustituir en las pruebas.
final GetIt sl = GetIt.instance;

Future<void> inicializarDependencias() async {
  // --- Núcleo / seguridad / hardware / infraestructura ---
  sl.registerLazySingleton<SecureStorageService>(NativeSecureStorageService.new);
  sl.registerLazySingleton<JwtTokenService>(
    () => JwtTokenService(sl<SecureStorageService>()),
  );
  sl.registerLazySingleton<MediaPickerService>(NativeMediaPickerService.new);
  sl.registerLazySingleton<ApiClient>(
    () => ApiClient(
      proveedorToken: () => sl<JwtTokenService>().obtenerTokenValido(),
    ),
  );
  sl.registerLazySingleton<AppDatabase>(() => AppDatabase.instancia);
  sl.registerLazySingleton<NotificacionService>(NotificacionService.new);

  final SharedPreferences preferencias = await SharedPreferences.getInstance();
  sl.registerLazySingleton<SharedPreferences>(() => preferencias);

  // --- Feature: auth ---
  sl.registerLazySingleton<UsuariosLocalStore>(
    () => SqliteUsuariosStore(sl<AppDatabase>()),
  );
  sl.registerLazySingleton<AuthRemoteDataSource>(FirebaseAuthRemoteDataSource.new);
  sl.registerLazySingleton<AuthLocalDataSource>(
    () => AuthLocalDataSource(
      store: sl<UsuariosLocalStore>(),
      secureStorage: sl<SecureStorageService>(),
      jwtService: sl<JwtTokenService>(),
    ),
  );
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(remoto: sl(), local: sl()),
  );
  sl.registerLazySingleton<LoginUseCase>(() => LoginUseCase(sl()));
  sl.registerLazySingleton<RegistrarUsuarioUseCase>(
    () => RegistrarUsuarioUseCase(sl()),
  );
  sl.registerLazySingleton<RecuperarContrasenaUseCase>(
    () => RecuperarContrasenaUseCase(sl()),
  );
  sl.registerLazySingleton<ActualizarPerfilUseCase>(
    () => ActualizarPerfilUseCase(sl()),
  );

  // --- Feature: exams ---
  sl.registerLazySingleton<ExamenRemoteDataSource>(() => ExamenRemoteDataSource(sl()));
  sl.registerLazySingleton<ExamenLocalDataSource>(() => ExamenLocalDataSource(sl()));
  sl.registerLazySingleton<CalendarioOficialDataSource>(
    CalendarioFirestoreDataSource.new,
  );
  sl.registerLazySingleton<ExamenRepository>(
    () => ExamenRepositoryImpl(remoto: sl(), local: sl(), calendario: sl()),
  );

  sl.registerLazySingleton<CalendarioAdminRepository>(
    CalendarioAdminRepositoryImpl.new,
  );

  // --- Periodos de ETS (panel de administración) ---
  sl.registerLazySingleton<PeriodosRepository>(PeriodosRepositoryImpl.new);

  // --- Avisos oficiales ---
  sl.registerLazySingleton<AvisosRepository>(AvisosRepositoryImpl.new);

  // --- Bitácora del scraper ---
  sl.registerLazySingleton<BitacoraRepository>(BitacoraRepositoryImpl.new);

  // --- Feature: catalogs ---
  sl.registerLazySingleton<CatalogoRemoteDataSource>(() => CatalogoRemoteDataSource(sl()));
  sl.registerLazySingleton<CatalogoLocalDataSource>(() => CatalogoLocalDataSource(sl()));
  sl.registerLazySingleton<CatalogoRepository>(
    () => CatalogoRepositoryImpl(remoto: sl(), local: sl()),
  );

  // --- Calendario y trámite ETS ---
  sl.registerLazySingleton<CalendarioTelefonoService>(
    () => CalendarioTelefonoService(sl<SharedPreferences>()),
  );

  // --- Siembra de catálogos y exámenes ESCOM (sin credenciales hardcoded) ---
  await SembradorDatos(
    catalogoLocal: sl<CatalogoLocalDataSource>(),
    examenLocal: sl<ExamenLocalDataSource>(),
    preferencias: sl<SharedPreferences>(),
  ).sembrarSiHaceFalta();
}
