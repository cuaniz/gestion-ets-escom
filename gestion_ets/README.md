# gestion_ets

App Android para consultar y administrar la oferta de ETS de la ESCOM.

## Demostración del inicio de sesión

Ejecuta estos pasos desde esta carpeta y en el teléfono o emulador que usarás para exponer.

1. Ejecuta `flutter run -t lib/main_demo.dart`. En la pantalla de entrada,
   elige **Preparar administrador de demo** y registra un correo, una contraseña
   y una respuesta de recuperación para la demostración. Si ya había una sesión
   activa, ciérrala antes de preparar el administrador.
2. Cierra esa ejecución y arranca la aplicación normal con `flutter run` en el
   mismo dispositivo. Conserva los datos de la app entre ambas ejecuciones.
3. Entra con tu cuenta administrativa, edita un ETS y cierra sesión.
4. Usa **Crear cuenta** para registrar un estudiante o inicia sesión si ya lo
   registraste. Busca el ETS que editaste y agrégalo a **Mis ETS**.

La preparación funciona con cuentas estudiantiles ya registradas y solo se
ofrece si en ese dispositivo no hay una cuenta administrativa. Las credenciales
de la demo se eligen en el teléfono y se guardan de forma local. La pantalla de
preparación solo se incluye en el arranque de demo.

Cada cuenta tiene su propia agenda y seguimiento locales. En instalaciones
anteriores estos datos se guardaban juntos, sin identificar a su propietario.
Se conservan esos registros y no se asignan automáticamente a una cuenta.

## Cómo ejecutarla

Requiere Flutter (SDK de Dart 3.4 o superior) y un teléfono o emulador Android.

```powershell
flutter pub get
flutter run
```

No hace falta generar código (`build_runner`): los providers de Riverpod se
declaran a mano.

Para verificar el proyecto:

```powershell
flutter analyze
flutter test
```

Por defecto, la app intenta sincronizar con `https://api.gestionets.escom.ipn.mx/v1`.
Para usar otro backend, indícalo al compilar:

```powershell
flutter run --dart-define=API_BASE_URL=https://mi-servidor/v1
```

## Cómo funciona

- **Offline-first.** Todo se guarda en SQLite (`sqflite`) dentro del teléfono.
  Las pantallas leen siempre de esa base local. La sincronización con el
  backend se hace una vez al abrir la app y al jalar para refrescar. Si no hay
  conexión, los cambios del administrador quedan en una cola de pendientes y
  se suben en la siguiente sincronización.
- **Clean Architecture por funcionalidad.** Cada carpeta de `lib/features/`
  tiene tres capas:
  - `domain`: entidades, reglas y casos de uso, en Dart puro.
  - `data`: fuentes de datos local y remota, y la implementación de los repositorios.
  - `presentation`: pantallas, widgets y providers.
- **Dependencias.**
  - `get_it` (`lib/core/di/injection_container.dart`) construye una sola vez
    los servicios y repositorios.
  - La interfaz los obtiene solo con Riverpod (`lib/core/di/dependencias_providers.dart`).
    Por eso, en las pruebas se pueden sustituir con `ProviderScope(overrides: [...])`.
- **Seguridad.**
  - Las contraseñas y respuestas de seguridad se guardan como hash
    PBKDF2-HMAC-SHA256 con sal aleatoria, nunca en texto plano.
  - El token de sesión (JWT) se cifra con AES-256-GCM en el Android Keystore,
    mediante código Kotlin en `MainActivity.kt` llamado por un `MethodChannel`.
  - Solo se permiten conexiones HTTPS.

## Firma de la versión release

Sin configuración, `flutter build apk --release` firma con la llave de debug
(sirve para pruebas, no para publicar). Para firmar con tu propia llave:

1. Crea la llave siguiendo la [guía oficial](https://docs.flutter.dev/deployment/android#sign-the-app).
2. Crea `android/key.properties` con `storePassword`, `keyPassword`, `keyAlias`
   y `storeFile`. Ese archivo y la llave están en `.gitignore`: no los subas al
   repositorio.

El identificador de la app (`applicationId`) es `com.example.gestion_ets`.
Antes de publicar en una tienda conviene cambiarlo en
`android/app/build.gradle.kts`. Al cambiarlo, Android la trata como otra app
y no conserva los datos de la instalación anterior.
