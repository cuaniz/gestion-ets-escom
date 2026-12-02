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

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
