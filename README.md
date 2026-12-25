# Gestión de ETS — ESCOM-IPN

App Android hecha con **Flutter** para que los alumnos de la ESCOM consulten
el calendario de **ETS** (Exámenes a Título de Suficiencia), organicen los que
van a presentar y se preparen para ellos. Incluye un panel para que un
administrador publique avisos y corrija el calendario.

El calendario se obtiene **automáticamente** de la página oficial de la
escuela con un *scraper* que corre en GitHub Actions y lo guarda en Firebase.
La app funciona **sin internet** con la última copia descargada.

## Capturas

| Bienvenida | Inicio | Calendario | Detalle del ETS |
|---|---|---|---|
| <img src="docs/capturas/bienvenida.png" width="200" alt="Pantalla de bienvenida"> | <img src="docs/capturas/inicio.png" width="200" alt="Inicio con el periodo y Mis ETS"> | <img src="docs/capturas/calendario.png" width="200" alt="Calendario filtrado por carrera"> | <img src="docs/capturas/detalle.png" width="200" alt="Detalle de un examen"> |

| Ubicación del salón | Guía del trámite | Estadísticas |
|---|---|---|
| <img src="docs/capturas/ubicacion.png" width="200" alt="Esquema de edificios con el salón marcado"> | <img src="docs/capturas/guia.png" width="200" alt="Guía del trámite y calculadora"> | <img src="docs/capturas/estadisticas.png" width="200" alt="Estadísticas del periodo"> |

Los nombres y correos de los coordinadores están difuminados.

## Funcionalidades

### Para el alumno
- **Calendario de ETS** agrupado por fecha, con buscador que ignora acentos y
  mayúsculas y filtros por carrera, fecha, turno y tipo de periodo. Etiquetas
  automáticas cuando la materia pide proyecto, cuando hay que enviar un correo
  o cuando cambió de salón.
- **Mis ETS:** agenda personal con cuenta regresiva, aviso de traslapes (mismo
  día y turno) y seguimiento del trámite (pagado → inscrito → verificado en el
  SAES → presentado → calificación). Respaldo en la nube al iniciar sesión.
- **Guía del trámite** de ESCOM con checklist de pasos y documentos,
  calculadora de costo y **verificador de elegibilidad** (asistente de
  preguntas sí/no).
- **Avisos oficiales** con avisos fijados y fechas clave.
- **Notificaciones locales:** recordatorios antes de cada examen, avisos
  nuevos y fechas clave; cada quien elige qué recibir y con cuánta anticipación.
- **Detector de cambios:** si la página oficial cambia la fecha, el horario, el
  salón o la nota de un examen de Mis ETS, la app avisa y muestra el historial
  de cambios.
- **Modo "día del examen":** pantalla automática ese día con hora, salón,
  cuenta regresiva y checklist, y fotos del comprobante y la ficha de pago
  guardadas en el teléfono.
- **Plan de estudio:** reparte los temas entre los días que faltan, mide el
  avance y manda un recordatorio diario.
- **Historial y estadísticas** de periodos anteriores: materias por carrera,
  coordinadores frecuentes y materias que piden proyecto.
- **Exportar** un examen a `.ics` o al calendario del teléfono, y **widget** de
  pantalla de inicio con el próximo ETS.
- **Comunidad:** tips anónimos por materia (con votos y reportes) y grupos de
  estudio con enlace a WhatsApp, Telegram o Discord.
- **Ubicación del salón:** traduce el código (edificio-piso-salón) y lo
  marca en un esquema de los edificios.
- **Tutor con IA:** chat que resuelve dudas y genera ejercicios a partir de la
  guía oficial de cada materia (API de DeepSeek).

### Para el administrador
- Corregir u ocultar materias del calendario; las correcciones se conservan
  aunque el scraper vuelva a descargar la página.
- Publicar avisos, administrar periodos y editar la guía del trámite y las
  reglas del verificador sin publicar otra versión de la app.
- Moderar los tips y grupos reportados.
- Consultar la bitácora de ejecuciones del scraper.

## Tecnologías

| Parte | Tecnología |
|---|---|
| App | Flutter y Dart, Material 3 |
| Estado | Riverpod (sin generación de código) y `get_it` como raíz de composición |
| Arquitectura | Clean Architecture por funcionalidad (`domain`, `data`, `presentation`) |
| Datos locales | SQLite (`sqflite`), *offline-first* |
| Backend | Firebase Authentication y Cloud Firestore (con reglas de seguridad probadas) |
| Scraper | Dart puro (`html`, `googleapis_auth`) en GitHub Actions, programado |
| IA | API de DeepSeek; el texto de las guías se extrae de PDF con `pdftotext` |
| Android nativo | Kotlin para el widget, el cifrado en el Keystore y las fotos |

## Arquitectura

```mermaid
flowchart LR
    P[Página oficial de ETS] -->|scraper en GitHub Actions| F[(Cloud Firestore)]
    A[Panel del administrador] -->|avisos y correcciones| F
    F -->|descarga al abrir o refrescar| S[(SQLite en el teléfono)]
    S --> UI[Pantallas de la app]
    UI --> N[Notificaciones y widget]
    UI -->|preguntas| D[DeepSeek]
```

- Las pantallas **siempre leen de SQLite**. Firestore solo se consulta para
  actualizar esa copia, así que sin conexión la app sigue funcionando.
- El scraper **nunca borra datos**: si la página cambia de formato o trae
  muchas menos materias que antes, no aplica nada y registra el error en la
  bitácora.
- Las **reglas de Firestore** deciden quién puede leer o escribir cada cosa
  (por ejemplo, solo el administrador publica avisos y cada alumno solo ve su
  propio respaldo).

## Estructura del repositorio

```
gestion_ets/                 App Flutter
  lib/core/                  Piezas comunes: base de datos, red, seguridad, tema
  lib/features/              Una carpeta por funcionalidad (exams, avisos, tutor…)
  test/                      Pruebas unitarias y de widgets
  firestore.rules            Reglas de seguridad de Firestore
  firestore_tests/           Pruebas de las reglas con el emulador
scraper_ets/                 Scraper del calendario oficial (Dart)
.github/workflows/           Ejecución programada del scraper
docs/PLAN.md                 Especificación, avance y decisiones del proyecto
```

## Cómo ejecutarlo

Se necesita Flutter (Dart 3.4 o superior) y un teléfono o emulador Android.

```powershell
cd gestion_ets
flutter pub get
flutter run
```

El tutor con IA necesita una llave de DeepSeek; sin ella, la app funciona igual
y el tutor dice "no configurado". Los detalles están en
[gestion_ets/README.md](gestion_ets/README.md) y los del scraper en
[scraper_ets/README.md](scraper_ets/README.md).

## Pruebas

```powershell
cd gestion_ets; flutter analyze; flutter test      # app
cd scraper_ets; dart analyze; dart test            # scraper
cd gestion_ets/firestore_tests; npm test           # reglas de Firestore (necesita Java)
```

El parser del scraper se prueba con una copia de la página oficial cuyos
nombres y correos se reemplazaron por datos ficticios.

## Contexto

Proyecto escolar de la materia de aplicaciones móviles en la ESCOM-IPN (2026). No es una app oficial del IPN y no se conecta con el SAES.
