# Reglas para R8 (el optimizador que acorta el código en la versión release).

# device_calendar envía los calendarios y eventos a Flutter como JSON con
# Gson, que usa los NOMBRES de los campos. Si R8 los renombra (a, b, c…),
# en Flutter todo llega como null y la app no encuentra dónde escribir
# ("No se encontró un calendario en el teléfono donde escribir").
-keep class com.builttoroam.devicecalendar.** { *; }
