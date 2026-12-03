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

## Pendiente

Guardar en Firestore, ejecución programada en GitHub Actions y bitácora de
ejecuciones (requiere el proyecto de Firebase).
