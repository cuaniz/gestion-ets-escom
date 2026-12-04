# scraper_ets

Lee el calendario oficial de ETS de ESCOM-IPN
(https://uteycv.escom.ipn.mx/sacad/ets/) y lo convierte en datos
estructurados. Es Dart puro (sin Flutter) para poder correr en GitHub Actions.

## Qué hace el parser

- Separa cada materia en sus campos: materia, carrera, plan, fecha, horario,
  coordinador, correo, salón, enlaces de proyecto y guía, y nota.
- Normaliza los dos formatos de horario (`8:00 a 10:00 y 14:00 a 16:00` y
  `11:00-13:00hrs a 17:00-19:00hrs`) en franjas de inicio y fin.
- Detecta los cambios de salón (`4113-->CAMBIA A 2105/LS2`).
- Limpia las notas pegadas desde Word u Outlook y extrae sus enlaces.
- Marca las notas que piden proyecto (y distingue "no se requiere proyecto")
  o que piden enviar un correo.
- Quita el parámetro `be` de los enlaces, que cambia en cada carga y haría
  ver cambios que no existen.
- Si la página cambia de formato, lanza `FormatoNoReconocido` para que no se
  sobrescriban los datos guardados.

## Uso

```powershell
dart pub get
dart test
dart run bin/parsear.dart              # descarga la página y muestra un resumen
dart run bin/parsear.dart --json       # todas las entradas en JSON
```

`test/fixtures/calendario_ets_muestra.html` es una copia recortada de la
página real (9 materias) con los nombres y correos de los coordinadores
reemplazados por datos ficticios.

## Guardado en Firestore (`bin/sincronizar.dart`)

Lo ejecuta GitHub Actions (`.github/workflows/scraper_ets.yml`) cada 2 horas.
El programa decide si toca descargar (`lib/src/frecuencia.dart`):

- **En temporada de ETS** (de 30 días antes del primer examen a 2 días después
  del último, y en diciembre, enero, junio y julio): cada ~2 horas.
- **Fuera de temporada:** una vez al día.
- Con `--forzar` (o "Run workflow" en GitHub) descarga siempre.

Qué guarda (`lib/src/sincronizador.dart`):

| Colección | Documento | Contenido |
|---|---|---|
| `periodos` | `2026-2-especial` | título, periodo, tipo, `vigente`, `primerExamen`, `ultimoExamen`, `totalMaterias`, `ultimaRevision`, `ultimoCambio` |
| `examenes` | `2026-2-especial__sistemas-operativos-isc-2020` | los campos de `EntradaEts.aJson()` + `periodoId`, `periodo`, `enPagina`, `vistaPorPrimeraVez`, `actualizadoEn` y `cambios` (historial: `{fecha, campo, antes, despues}` cuando cambian fecha, horario, salón o nota; los últimos 20) |
| `bitacora_scraper` | `2026-12-03T18-17-02` (fecha UTC) | resultado (`conCambios`, `sinCambios` o `error`), materias leídas, nuevas, modificadas, retiradas (con detalle), advertencias, error y duración |

Cuidados con los datos:

- Si la descarga o el parseo fallan, **no se escribe nada** del calendario;
  solo se registra el error en la bitácora y la ejecución sale con código 1.
- Nunca se borran exámenes: si una materia desaparece queda `enPagina: false`.
- Si en el mismo periodo la página trae menos de la mitad de materias que
  antes, se toma como falla y no se aplica.
- Solo se escriben los documentos que cambiaron, y solo los campos del
  scraper: lo que agregue el administrador en otros campos (p. ej.
  `correcciones`, fechas de inscripción del periodo) se conserva.

### Guías para el tutor con IA (`bin/guias.dart`)

Después de guardar el calendario, el workflow descarga la guía oficial de
cada examen (un `.zip`, a veces un `.rar`, con un PDF), extrae su texto con
`pdftotext` y lo guarda en `guias/{id}` (`id` = nombre del archivo sin
extensión, p. ej. `guia_ets_C718`). Campos: `url`, `texto` (máximo 200 000
caracteres), `sinTexto` (PDF escaneado o sin PDF), `huella`, `actualizadaEn`
y `revisadaEn`. Una guía ya guardada se revisa cada 7 días y solo se vuelve a
extraer si el archivo cambió; "Run workflow" (`--forzar`) las procesa todas.
Necesita `unar` y `poppler-utils` (el workflow los instala).

### Configurar el secreto en GitHub (una sola vez)

1. Consola de Firebase → proyecto `gestion-ets` → ⚙️ Configuración del
   proyecto → **Cuentas de servicio** → **Generar nueva clave privada**. Se
   descarga un archivo `.json`.
2. GitHub → repositorio → **Settings → Secrets and variables → Actions → New
   repository secret**. Nombre: `FIREBASE_SERVICE_ACCOUNT`. Valor: todo el
   contenido del `.json`.
3. Borrar el `.json` de la computadora. **Nunca subirlo al repositorio**: da
   acceso total a la base de datos.
4. Pestaña **Actions → Scraper de ETS → Run workflow** para la primera carga.

GitHub pausa los workflows programados de un repositorio público tras 60 días
sin actividad; si pasa, se reactivan desde la pestaña Actions.

### Probar sin tocar la base real (emulador)

Desde `gestion_ets/firestore_tests` (necesita Java en el PATH):

```powershell
firebase emulators:exec --only firestore --project demo-gestion-ets --config ../firebase.json "cd ../../scraper_ets && dart run bin/sincronizar.dart --forzar"
```
