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
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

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

        /** Fechas en español de México ("dic", "jueves"). */
        private val ES_MX = Locale("es", "MX")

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
        val pendientes = leerEts(widgetData.getString(CLAVE, null))
            .filter { it.inicio + DURACION_MS > ahora }
        val proximo = pendientes.firstOrNull()
        // Cuántos ETS más hay después del que se muestra ("+2 más").
        val despues = (pendientes.size - 1).coerceAtLeast(0)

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
                mostrarEts(context, vistas, proximo, ahora, despues)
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
        // Sin día ni mes: el recuadro muestra un "+".
        vistas.setViewVisibility(R.id.widget_dia, View.GONE)
        vistas.setViewVisibility(R.id.widget_mes, View.GONE)
        vistas.setViewVisibility(R.id.widget_ic_vacio, View.VISIBLE)
        vistas.setViewVisibility(R.id.widget_ic_hora, View.GONE)
        vistas.setViewVisibility(R.id.widget_fila_salon, View.GONE)
        vistas.setViewVisibility(R.id.widget_mas, View.GONE)
        vistas.setViewVisibility(R.id.widget_pastilla, View.GONE)
    }

    private fun mostrarEts(
        context: Context,
        vistas: RemoteViews,
        ets: Ets,
        ahora: Long,
        despues: Int,
    ) {
        val inicio = Date(ets.inicio)
        val fin = Date(ets.inicio + DURACION_MS)
        val hora = SimpleDateFormat("HH:mm", ES_MX)
        val diaSemana = SimpleDateFormat("EEEE", ES_MX).format(inicio)
            .replaceFirstChar { it.titlecase(ES_MX) }

        vistas.setTextViewText(R.id.widget_dia, SimpleDateFormat("d", ES_MX).format(inicio))
        vistas.setTextViewText(
            R.id.widget_mes,
            SimpleDateFormat("MMM", ES_MX).format(inicio).replace(".", "").uppercase(ES_MX),
        )
        vistas.setViewVisibility(R.id.widget_dia, View.VISIBLE)
        vistas.setViewVisibility(R.id.widget_mes, View.VISIBLE)
        vistas.setViewVisibility(R.id.widget_ic_vacio, View.GONE)

        vistas.setTextViewText(R.id.widget_materia, ets.materia)
        vistas.setTextViewText(
            R.id.widget_cuando,
            "$diaSemana · ${hora.format(inicio)}–${hora.format(fin)}",
        )
        vistas.setViewVisibility(R.id.widget_ic_hora, View.VISIBLE)
        vistas.setTextViewText(R.id.widget_salon, "Salón ${ets.salon}")
        vistas.setViewVisibility(
            R.id.widget_fila_salon,
            if (ets.salon.isBlank()) View.GONE else View.VISIBLE,
        )

        if (despues > 0) {
            vistas.setTextViewText(R.id.widget_mas, "+$despues más")
            vistas.setViewVisibility(R.id.widget_mas, View.VISIBLE)
        } else {
            vistas.setViewVisibility(R.id.widget_mas, View.GONE)
        }

        vistas.setViewVisibility(R.id.widget_pastilla, View.VISIBLE)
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
