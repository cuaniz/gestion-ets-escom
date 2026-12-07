# Reglas para R8 (el optimizador que acorta el código en la versión release).

# device_calendar envía los calendarios y eventos a Flutter como JSON con
# Gson, que usa los NOMBRES de los campos. Si R8 los renombra (a, b, c…),
# en Flutter todo llega como null y la app no encuentra dónde escribir
# ("No se encontró un calendario en el teléfono donde escribir").
-keep class com.builttoroam.devicecalendar.** { *; }

# flutter_local_notifications guarda los recordatorios programados como JSON
# con Gson y los vuelve a leer cuando llega la hora (ScheduledNotificationReceiver).
# Si R8 renombra sus clases o quita la información de tipos que usa Gson,
# Android despierta a la app a la hora correcta pero la notificación no se
# muestra. Las notificaciones inmediatas (p. ej. "Nuevo aviso") no se ven
# afectadas porque no pasan por ese guardado.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep public class * implements java.lang.reflect.Type
