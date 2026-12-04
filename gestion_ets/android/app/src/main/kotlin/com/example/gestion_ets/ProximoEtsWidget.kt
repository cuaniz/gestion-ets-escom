package com.example.gestion_ets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray

/**
 * Widget de pantalla de inicio **"Próximo ETS"** (F2.6).
 *
 * Cómo funciona:
 * 1. La app (Dart, `widget_inicio_service.dart`) guarda con `home_widget` un
 *    texto JSON con los próximos ETS de Mis ETS en la clave `proximos_ets`
 *    y le pide al widget que se redibuje.
 * 2. Android llama a [onUpdate] en ese momento y además cada 30 minutos
 *    (ver `res/xml/widget_proximo_ets_info.xml`), aunque la app esté cerrada.
 * 3. Aquí se elige el primer ETS que todavía no termina y se llena el diseño
 *    `res/layout/widget_proximo_ets.xml`.
 */
class ProximoEtsWidget : HomeWidgetProvider() {

    companion object {
        /** Misma clave que `claveProximosEtsWidget` en Dart. */
        private const val CLAVE = "proximos_ets"

        /** Duración típica de un ETS (igual que `duracionExamenHoras`). */
        private const val DURACION_MS = 2L * 60 * 60 * 1000

        private const val HORA_MS = 60L * 60 * 1000
        private const val DIA_MS = 24 * HORA_MS
    }

    /** Un ETS leído del JSON. */
    private data class Ets(
        val materia: String,
        val cuando: String,
        val salon: String,
        val inicio: Long,
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val ahora = System.currentTimeMillis()
        val proximo = leerEts(widgetData.getString(CLAVE, null))
            .firstOrNull { it.inicio + DURACION_MS > ahora }

        for (id in appWidgetIds) {
            val vistas = RemoteViews(context.packageName, R.layout.widget_proximo_ets)

            // Al tocar el widget se abre la app.
            vistas.setOnClickPendingIntent(
                R.id.widget_raiz,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
            )

            if (proximo == null) {
                mostrarSinEts(context, vistas)
            } else {
                mostrarEts(context, vistas, proximo, ahora)
            }
            appWidgetManager.updateAppWidget(id, vistas)
        }
    }

    /** Convierte el JSON en la lista de ETS; si viene dañado, lista vacía. */
    private fun leerEts(json: String?): List<Ets> {
        if (json.isNullOrBlank()) return emptyList()
        return try {
            val arreglo = JSONArray(json)
            (0 until arreglo.length()).map { i ->
                val o = arreglo.getJSONObject(i)
                Ets(
                    materia = o.optString("materia"),
                    cuando = o.optString("cuando"),
                    salon = o.optString("salon"),
                    inicio = o.optLong("inicio"),
                )
            }.sortedBy { it.inicio }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun mostrarSinEts(context: Context, vistas: RemoteViews) {
        vistas.setTextViewText(R.id.widget_materia, context.getString(R.string.widget_sin_ets))
        vistas.setTextViewText(R.id.widget_cuando, context.getString(R.string.widget_abre_app))
        vistas.setTextViewText(R.id.widget_salon, "")
        vistas.setViewVisibility(R.id.widget_falta, View.GONE)
        vistas.setViewVisibility(R.id.widget_cronometro, View.GONE)
    }

    private fun mostrarEts(context: Context, vistas: RemoteViews, ets: Ets, ahora: Long) {
        vistas.setTextViewText(R.id.widget_materia, ets.materia)
        vistas.setTextViewText(R.id.widget_cuando, ets.cuando)
        vistas.setTextViewText(R.id.widget_salon, "Salón ${ets.salon}")

        val falta = ets.inicio - ahora
        val puedeContarAtras = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N
        if (falta in 1 until DIA_MS && puedeContarAtras) {
            // Último día: el Chronometer cuenta hacia atrás él solo cada
            // segundo. Su "base" se mide con el reloj desde que encendió el
            // teléfono (elapsedRealtime), no con la hora normal.
            val base = SystemClock.elapsedRealtime() + falta
            vistas.setChronometer(R.id.widget_cronometro, base, "Faltan %s", true)
            vistas.setChronometerCountDown(R.id.widget_cronometro, true)
            vistas.setViewVisibility(R.id.widget_cronometro, View.VISIBLE)
            vistas.setViewVisibility(R.id.widget_falta, View.GONE)
        } else {
            // Más de un día (o Android 6 y anteriores): texto que se
            // recalcula en cada actualización (cada 30 minutos).
            vistas.setTextViewText(R.id.widget_falta, textoFalta(context, falta))
            vistas.setViewVisibility(R.id.widget_falta, View.VISIBLE)
            vistas.setViewVisibility(R.id.widget_cronometro, View.GONE)
        }
    }

    /** Igual que `textoCuentaRegresiva` en Dart, sin los minutos. */
    private fun textoFalta(context: Context, falta: Long): String {
        if (falta <= 0) return context.getString(R.string.widget_en_curso)
        val dias = falta / DIA_MS
        val horas = (falta % DIA_MS) / HORA_MS
        return when {
            dias > 0 && horas > 0 -> "Faltan $dias d $horas h"
            dias > 0 -> "Faltan $dias d"
            horas > 0 -> "Faltan $horas h"
            else -> "Falta menos de 1 h"
        }
    }
}
