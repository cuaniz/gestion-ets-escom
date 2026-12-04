# gestion_ets

App Android para consultar y administrar la oferta de ETS de la ESCOM.

## Cuentas y roles (Firebase)

Las cuentas viven en **Firebase Authentication** (proyecto `gestion-ets`) y su
rol en **Firestore**, en el documento `usuarios/{uid}`. Toda cuenta nueva es de
estudiante: desde la app nadie puede darse el rol de administrador.

### Hacer administrador a una cuenta
1. Crea la cuenta desde la app (**Crear cuenta**) e inicia sesión una vez con
   internet, para que se cree su documento en Firestore.
2. En la [consola de Firebase](https://console.firebase.google.com/project/gestion-ets/firestore),
   entra a **Firestore Database** → colección `usuarios` → el documento de esa
   cuenta (su ID es el UID que aparece en **Authentication**).
3. Cambia el campo `rol` de `estudiante` a `administrador` y guarda.
4. En la app, cierra sesión y vuelve a entrar: ya abre el panel administrativo.

Después, un administrador puede cambiar el rol de otras cuentas.

### Sin internet
Al iniciar sesión con internet se guarda una copia de la cuenta en el teléfono
(hash PBKDF2), así que después se puede entrar sin conexión. Las cuentas que
antes solo existían en el teléfono se suben a Firebase la primera vez que
inician sesión con internet, sin perder su agenda.

Para recuperar la contraseña, con internet Firebase envía un enlace al correo;
sin internet se usa la pregunta de seguridad (cambia la contraseña solo en ese
teléfono).

Cada cuenta tiene su propia agenda y seguimiento locales. En instalaciones
anteriores estos datos se guardaban juntos, sin identificar a su propietario.
Se conservan esos registros y no se asignan automáticamente a una cuenta.

### Reglas de seguridad
Están en `firestore.rules`. Para probarlas con el emulador (requiere Java) y
publicarlas:

```powershell
cd firestore_tests; npm install; npm test
```

```powershell
firebase deploy --only firestore:rules
```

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

## Tutor con IA (DeepSeek)

El tutor usa la API de DeepSeek. La llave **no va en el código** ni se sube a
GitHub: se pasa al compilar desde un archivo que Git ignora.

1. Copia `deepseek.example.json` como `deepseek.json` (en esta carpeta) y pon
   tu llave en `DEEPSEEK_API_KEY`.
2. Ejecuta o compila con ese archivo:

```powershell
flutter run --dart-define-from-file=deepseek.json
```

```powershell
flutter build apk --dart-define-from-file=deepseek.json
```

Sin ese archivo la app funciona igual, pero el tutor dice "no configurado".
La llave queda dentro del APK (cualquiera que lo tenga podría sacarla), así
que solo es para el proyecto escolar: al terminar, **bórrala en la página de
DeepSeek** (API keys) para que deje de servir.

## Cómo funciona

- **Offline-first.** Todo se guarda en SQLite (`sqflite`) dentro del teléfono.
  Las pantallas leen siempre de esa base local. El calendario oficial se
  descarga de Firestore una vez al abrir la app y al jalar para refrescar; si
  no hay conexión, se sigue usando la última copia guardada.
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
