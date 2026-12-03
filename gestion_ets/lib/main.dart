import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/di/injection_container.dart';
import 'core/error/global_error_handler.dart';
import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'features/ets_process/presentation/providers/ets_proceso_provider.dart';
import 'features/notifications/domain/notificacion_service.dart';
import 'routing/app_router.dart';

Future<void> main() => iniciarAplicacion();

Future<void> iniciarAplicacion({bool prepararDemo = false}) async {
  WidgetsFlutterBinding.ensureInitialized();
  GlobalErrorHandler.instalar();

  await initializeDateFormatting('es_MX');

  // Firebase es opcional para arrancar: la app es offline-first y sigue
  // funcionando con SQLite si Firebase no se puede inicializar.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } on Exception catch (error) {
    debugPrint('Aviso al inicializar Firebase: $error');
  }

  await inicializarDependencias();

  try {
    await sl<NotificacionService>().inicializar();
  } on Exception catch (error) {
    debugPrint('Aviso al inicializar notificaciones: $error');
  }

  runApp(ProviderScope(child: GestionEtsApp(prepararDemo: prepararDemo)));
}

/// Raíz de la aplicación: ensambla el tema **Material Design 3** (respetando
/// la preferencia de tema del usuario), la inyección de dependencias y el
/// enrutador con nombre.
class GestionEtsApp extends ConsumerWidget {
  const GestionEtsApp({super.key, this.prepararDemo = false});

  final bool prepararDemo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeMode modoTema = ref.watch(temaModoProvider);

    return MaterialApp(
      title: 'Gestión de ETS — ESCOM',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.claro,
      darkTheme: AppTheme.oscuro,
      themeMode: modoTema,
      initialRoute: RutasApp.inicio,
      onGenerateRoute: (configuracion) =>
          AppRouter.generarRuta(configuracion, prepararDemo: prepararDemo),
      locale: const Locale('es', 'MX'),
      supportedLocales: const <Locale>[Locale('es', 'MX'), Locale('en', 'US')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
