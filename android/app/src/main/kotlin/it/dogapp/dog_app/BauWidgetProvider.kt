package it.dogapp.dog_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.content.res.ColorStateList
import android.net.Uri
import android.os.Bundle
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

abstract class BauWidgetProvider(
    private val kind: String,
    private val muffin: Int,
    private val title: Int,
    private val list: Boolean = false,
) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(context, manager, it) }
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        render(context, manager, id)
    }

    private fun action(context: Context, id: Int, slot: Int, action: String, animal: String?, collection: Boolean = false): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            if (action.isNotEmpty()) putExtra("bau_widget_action", action)
            if (!animal.isNullOrEmpty()) putExtra("bau_widget_animal", animal)
        }
        val mutability = if (collection) {
            if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
        } else PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getActivity(context, id * 32 + slot, intent, PendingIntent.FLAG_UPDATE_CURRENT or mutability)
    }

    private fun render(context: Context, manager: AppWidgetManager, id: Int) {
        if (list) return renderList(context, manager, id)
        if (kind == "stats" || kind == "muffin") return renderDashboard(context, manager, id)
        val snapshot = runCatching { JSONObject(context.getSharedPreferences("baubook_widgets", Context.MODE_PRIVATE).getString("snapshot", "{}") ?: "{}") }.getOrDefault(JSONObject())
        val labels = snapshot.optJSONObject("labels") ?: JSONObject()
        val colors = snapshot.optJSONObject("colors") ?: JSONObject()
        fun label(key: String, fallback: String) = labels.optString(key, fallback)
        fun color(key: String, fallback: Int) = colors.optLong(key, fallback.toLong()).toInt()
        val ink = color("panelInk", 0xff51291d.toInt())
        val accent = color("accent", 0xffa05c32.toInt())
        val enabled = snapshot.optBoolean("enabled")
        val fresh = snapshot.optLong("expires") > System.currentTimeMillis()
        val active = enabled && fresh
        val selected = snapshot.optString("selectedId").ifEmpty { null }
        val views = RemoteViews(context.packageName, R.layout.bau_widget)
        val panel = color("panel", 0xfffaf5e9.toInt())
        val options = manager.getAppWidgetOptions(id)
        val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 250
        val heightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT).takeIf { it > 0 } ?: 140
        val card = runCatching { cardBitmap(context, widthDp, heightDp, panel, accent, colors.optInt("radius", 26)) }.getOrNull()
        if (card != null) {
            views.setImageViewBitmap(R.id.bau_bg, card)
        } else {
            views.setInt(R.id.bau_root, "setBackgroundColor", panel)
        }
        decorateHeader(context, views, colors, R.drawable.bau_widget_ic_bolt)
        views.setTextViewText(R.id.bau_title, label(kind, context.getString(title)))
        views.setTextColor(R.id.bau_title, ink)
        views.setTextColor(R.id.bau_summary, ink)
        val route = "settings"
        views.setOnClickPendingIntent(R.id.bau_root, action(context, id, 0, route, selected))
        views.setOnClickPendingIntent(R.id.bau_header, action(context, id, 0, route, selected))
        listOf(R.id.bau_quick0, R.id.bau_quick1).forEach { views.setViewVisibility(it, View.GONE) }
        views.setViewVisibility(R.id.bau_summary, View.VISIBLE)
        if (!active) {
            views.setTextViewText(R.id.bau_summary, if (enabled || !snapshot.has("enabled")) label("refresh", "Open BauBook") else label("locked", "BauBook Plus"))
        } else {
            views.setViewVisibility(R.id.bau_summary, View.GONE)
            listOf(R.id.bau_quick0, R.id.bau_quick1).forEach { views.setViewVisibility(it, View.VISIBLE) }
            val buttons = intArrayOf(R.id.bau_action0, R.id.bau_action1, R.id.bau_action2, R.id.bau_action3)
            val pills = intArrayOf(R.id.bau_pill0, R.id.bau_pill1, R.id.bau_pill2, R.id.bau_pill3)
            val slots = intArrayOf(R.id.bau_slot0, R.id.bau_slot1, R.id.bau_slot2, R.id.bau_slot3)
            val icons = intArrayOf(R.id.bau_ic0, R.id.bau_ic1, R.id.bau_ic2, R.id.bau_ic3)
            val accentInk = color("accentInk", -1)
            val pillWidthDp = ((widthDp - 34) / 2).coerceAtLeast(60)
            val secondary = color("secondaryPanel", 0xffdff2fd.toInt())
            val secondaryInk = color("secondaryInk", ink)
            listOf("event", "newTherapy", "weight", "note").forEachIndexed { index, key ->
                views.setTextViewText(buttons[index], label(if (key == "weight") "logWeight" else key, key))
                val tileColor = tileSurface(panel, secondary, accent, index)
                val tileInk = readable(tileColor, ink)
                val pill = runCatching { surfaceBitmap(context, pillWidthDp, 44, tileColor, 12f) }.getOrNull()
                views.setTextColor(buttons[index], tileInk)
                views.setInt(icons[index], "setColorFilter", readable(tileColor, accent))
                if (pill != null) {
                    views.setImageViewBitmap(pills[index], pill)
                } else {
                    views.setInt(slots[index], "setBackgroundColor", tileColor)
                }
                views.setOnClickPendingIntent(slots[index], action(context, id, index + 8, key, selected))
            }
        }
        manager.updateAppWidget(id, views)
    }

    /// Widget con elenco scorrevole: animali, scadenze e terapie del giorno.
    private fun renderList(context: Context, manager: AppWidgetManager, id: Int) {
        val snapshot = runCatching {
            JSONObject(
                context.getSharedPreferences("baubook_widgets", Context.MODE_PRIVATE)
                    .getString("snapshot", "{}") ?: "{}"
            )
        }.getOrDefault(JSONObject())
        val labels = snapshot.optJSONObject("labels") ?: JSONObject()
        val colors = snapshot.optJSONObject("colors") ?: JSONObject()
        fun label(key: String, fallback: String) = labels.optString(key, fallback)
        fun color(key: String, fallback: Int) = colors.optLong(key, fallback.toLong()).toInt()
        val ink = color("panelInk", 0xff51291d.toInt())
        val softInk = (ink and 0x00FFFFFF) or 0xD9000000.toInt()
        val accent = color("accent", 0xffa05c32.toInt())
        val enabled = snapshot.optBoolean("enabled")
        val active = enabled && snapshot.optLong("expires") > System.currentTimeMillis()
        val selected = snapshot.optString("selectedId").ifEmpty { null }
        val views = RemoteViews(context.packageName, if (kind == "therapy") R.layout.bau_widget_therapy_list else R.layout.bau_widget_list)
        val options = manager.getAppWidgetOptions(id)
        val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 250
        val heightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT).takeIf { it > 0 } ?: 160
        val panel = color("panel", 0xfffaf5e9.toInt())
        val card = runCatching { cardBitmap(context, widthDp, heightDp, panel, accent, colors.optInt("radius", 26)) }.getOrNull()
        if (card != null) views.setImageViewBitmap(R.id.bau_bg, card)
        decorateHeader(context, views, colors, if (kind == "therapy") R.drawable.bau_widget_ic_therapy else R.drawable.bau_widget_ic_event)
        views.setTextViewText(R.id.bau_title, label(kind, context.getString(title)))
        views.setTextColor(R.id.bau_title, ink)
        views.setTextColor(R.id.bau_summary, softInk)
        views.setOnClickPendingIntent(
            R.id.bau_header,
            action(context, id, 0, if (active) kind else "settings", selected)
        )
        views.setViewVisibility(R.id.bau_progress, View.GONE)
        views.setViewVisibility(R.id.bau_all, View.GONE)
        views.setViewVisibility(R.id.bau_all_bg, View.GONE)
        if (active) {
            val section = widgetListSection(snapshot, kind)
            views.setTextViewText(R.id.bau_summary, section?.optString("summary") ?: label("refresh", "BauBook"))
            if (kind == "therapy") {
                val count = section?.optInt("count") ?: 0
                val done = section?.optInt("done") ?: 0
                if (count > 0) {
                    views.setViewVisibility(R.id.bau_progress, View.VISIBLE)
                    views.setProgressBar(R.id.bau_progress, count, done, false)
                    if (Build.VERSION.SDK_INT >= 31) {
                        views.setColorStateList(R.id.bau_progress, "setProgressTintList", ColorStateList.valueOf(accent))
                    }
                }
            }
            views.setViewVisibility(R.id.bau_all, View.VISIBLE)
            views.setViewVisibility(R.id.bau_all_bg, View.VISIBLE)
            views.setTextViewText(R.id.bau_all, label("all", "View all"))
            val footer = color("secondaryPanel", 0xffdff2fd.toInt())
            views.setTextColor(R.id.bau_all, color("secondaryInk", ink))
            views.setImageViewBitmap(R.id.bau_all_bg, surfaceBitmap(context, (widthDp - 24).coerceAtLeast(60), 27, footer, 14f))
            views.setOnClickPendingIntent(R.id.bau_all, action(context, id, 18, kind, selected))
            views.setViewVisibility(R.id.bau_list, View.VISIBLE)
            views.setTextViewText(R.id.bau_empty, if (snapshot.optBoolean("details")) label(if (kind == "therapy") "noTherapies" else "noDeadlines", "—") else label("privacy", "Details hidden"))
            views.setTextColor(R.id.bau_empty, softInk)
            views.setEmptyView(R.id.bau_list, R.id.bau_empty)
            views.setRemoteAdapter(
                R.id.bau_list,
                Intent(context, BauAnimalsWidgetService::class.java).apply {
                    // RemoteViews factories are cached by Intent identity, not extras.
                    // Keep each widget and each type independent.
                    data = Uri.parse("baubook-widget://list/$kind/$id/${widthDp >= 230}")
                    putExtra("wide", widthDp >= 230)
                    putExtra("kind", kind)
                }
            )
            views.setPendingIntentTemplate(
                R.id.bau_list,
                action(context, id, 16, "", null, collection = true)
            )
        } else {
            views.setTextViewText(
                R.id.bau_summary,
                if (enabled || !snapshot.has("enabled")) label("refresh", "BauBook") else label("locked", "BauBook Plus")
            )
            views.setViewVisibility(R.id.bau_list, View.GONE)
            views.setViewVisibility(R.id.bau_empty, View.GONE)
        }
        manager.updateAppWidget(id, views)
        if (active) manager.notifyAppWidgetViewDataChanged(id, R.id.bau_list)
    }

    private fun renderDashboard(context: Context, manager: AppWidgetManager, id: Int) {
        val snapshot = runCatching { JSONObject(context.getSharedPreferences("baubook_widgets", Context.MODE_PRIVATE).getString("snapshot", "{}") ?: "{}") }.getOrDefault(JSONObject())
        val labels = snapshot.optJSONObject("labels") ?: JSONObject()
        val colors = snapshot.optJSONObject("colors") ?: JSONObject()
        fun label(key: String, fallback: String = "") = labels.optString(key, fallback)
        fun color(key: String, fallback: Int) = colors.optLong(key, fallback.toLong()).toInt()
        val active = snapshot.optBoolean("enabled") && snapshot.optLong("expires") > System.currentTimeMillis()
        val selected = snapshot.optString("selectedId").ifEmpty { null }
        val muffinCard = kind == "muffin"
        val views = RemoteViews(context.packageName, if (muffinCard) R.layout.bau_widget_muffin else R.layout.bau_widget_stats)
        val options = manager.getAppWidgetOptions(id)
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 250
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT).takeIf { it > 0 } ?: 160
        val panel = color("panel", 0xfffbf6ea.toInt())
        val accent = color("accent", 0xff176abb.toInt())
        val ink = color("panelInk", 0xff542719.toInt())
        val secondary = color("secondaryPanel", 0xffdff2fd.toInt())
        val secondaryInk = color("secondaryInk", ink)
        val accentInk = color("accentInk", -1)
        views.setImageViewBitmap(R.id.bau_bg, cardBitmap(context, width, height, panel, accent, colors.optInt("radius", 26)))
        if (muffinCard) {
            views.setImageViewResource(R.id.bau_muffin, muffin)
            views.setInt(R.id.bau_muffin_heart, "setColorFilter", accent)
        } else {
            decorateHeader(context, views, colors, R.drawable.bau_widget_ic_stats)
        }
        views.setTextViewText(R.id.bau_title, label(kind, context.getString(title)))
        views.setTextColor(R.id.bau_title, ink)
        views.setTextColor(R.id.bau_summary, ink)
        views.setOnClickPendingIntent(R.id.bau_root, action(context, id, 0, "settings", selected))
        val today = java.time.LocalDate.now().toString()
        if (muffinCard) {
            val state = snapshot.optJSONObject("muffinDays")?.optJSONObject(today)
            val scenario = if (state == null) "" else state.optString("scenario")
            val calendar = java.util.Calendar.getInstance()
            val minute = calendar.get(java.util.Calendar.HOUR_OF_DAY) * 60 + calendar.get(java.util.Calendar.MINUTE)
            val pending = if (state != null && state.has("pending") && !state.isNull("pending")) state.optInt("pending") else null
            val suggestion = widgetSuggestion(scenario, pending, minute)
            val inactiveLabel = if (snapshot.optBoolean("enabled") || !snapshot.has("enabled")) label("refresh", "BauBook") else label("locked", "BauBook Plus")
            views.setTextViewText(R.id.bau_summary, if (active) label(suggestion.message, "BauBook") else inactiveLabel)
            views.setTextViewText(R.id.bau_all, if (active) label(suggestion.button, "BauBook") else inactiveLabel)
            views.setTextColor(R.id.bau_all, accentInk)
            views.setTextColor(R.id.bau_summary, secondaryInk)
            views.setImageViewBitmap(R.id.bau_message_bg, bubbleBitmap(context, (width * 6 / 11 - 12).coerceAtLeast(60), 85, secondary))
            views.setImageViewBitmap(R.id.bau_all_bg, surfaceBitmap(context, (width * 6 / 11 - 12).coerceAtLeast(60), 32, accent, 15f))
            views.setOnClickPendingIntent(R.id.bau_all, action(context, id, 20, if (active) suggestion.action else "settings", selected))
        } else {
            val values = snapshot.optJSONObject("statsDays")?.optJSONObject(today)?.optJSONArray("values")
            val slots = intArrayOf(R.id.bau_stat_slot0, R.id.bau_stat_slot1, R.id.bau_stat_slot2, R.id.bau_stat_slot3)
            val backgrounds = intArrayOf(R.id.bau_stat_bg0, R.id.bau_stat_bg1, R.id.bau_stat_bg2, R.id.bau_stat_bg3)
            val icons = intArrayOf(R.id.bau_stat_icon0, R.id.bau_stat_icon1, R.id.bau_stat_icon2, R.id.bau_stat_icon3)
            val counts = intArrayOf(R.id.bau_stat_value0, R.id.bau_stat_value1, R.id.bau_stat_value2, R.id.bau_stat_value3)
            val titles = intArrayOf(R.id.bau_stat_label0, R.id.bau_stat_label1, R.id.bau_stat_label2, R.id.bau_stat_label3)
            views.setViewVisibility(R.id.bau_summary, if (active && values != null) View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.bau_summary, if (active) label("refresh", "BauBook") else label("locked", "BauBook Plus"))
            listOf("petsCount", "activeCount", "dueCount", "eventsCount").forEachIndexed { i, key ->
                val bg = tileSurface(panel, secondary, accent, i)
                val fg = readable(bg, ink)
                views.setImageViewBitmap(backgrounds[i], surfaceBitmap(context, (width / 2 - 12).coerceAtLeast(60), 50, bg, 12f))
                views.setInt(icons[i], "setColorFilter", readable(bg, accent))
                views.setTextColor(counts[i], fg)
                views.setTextColor(titles[i], fg)
                views.setTextViewText(counts[i], if (active && values != null) values.optInt(i).toString() else "—")
                views.setTextViewText(titles[i], label(key))
                views.setOnClickPendingIntent(slots[i], action(context, id, 21 + i, if (active) listOf("animals", "therapy", "deadlines", "events")[i] else "settings", null))
            }
        }
        manager.updateAppWidget(id, views)
    }

    private fun decorateHeader(context: Context, views: RemoteViews, colors: JSONObject, icon: Int) {
        val panel = colors.optLong("panel", 0xfffbf6ea.toLong()).toInt()
        val secondary = colors.optLong("secondaryPanel", 0xffdff2fd.toLong()).toInt()
        val accent = colors.optLong("accent", 0xff176abb.toLong()).toInt()
        val bg = mix(secondary, panel, 0.12f)
        views.setImageViewBitmap(R.id.bau_section_bg, surfaceBitmap(context, 38, 38, bg, 12f))
        views.setImageViewResource(R.id.bau_section_icon, icon)
        views.setInt(R.id.bau_section_icon, "setColorFilter", readable(bg, accent))
        views.setImageViewResource(R.id.bau_muffin, muffin)
    }

    companion object {
        fun mix(a: Int, b: Int, t: Float): Int = Color.rgb(
            (Color.red(a) + (Color.red(b) - Color.red(a)) * t).toInt(),
            (Color.green(a) + (Color.green(b) - Color.green(a)) * t).toInt(),
            (Color.blue(a) + (Color.blue(b) - Color.blue(a)) * t).toInt()
        )

        fun readable(bg: Int, preferred: Int): Int {
            fun contrast(a: Int, b: Int): Float {
                val x = Color.luminance(a); val y = Color.luminance(b)
                return (maxOf(x, y) + 0.05f) / (minOf(x, y) + 0.05f)
            }
            return if (contrast(bg, preferred) >= 4.5f) preferred else if (contrast(bg, Color.WHITE) >= contrast(bg, Color.BLACK)) Color.WHITE else Color.BLACK
        }

        fun tileSurface(panel: Int, secondary: Int, accent: Int, i: Int): Int = when (i) {
            0 -> secondary
            1 -> mix(panel, accent, 0.17f)
            2 -> mix(secondary, panel, 0.32f)
            else -> mix(panel, accent, 0.09f)
        }

        /// Theme-colored card with an optional curved header.
        fun cardBitmap(context: Context, widthDp: Int, heightDp: Int, panel: Int, accent: Int, corner: Int = 26, headerDp: Int = 0): Bitmap {
            val d = minOf(context.resources.displayMetrics.density, 2f, 900f / maxOf(widthDp, heightDp).coerceAtLeast(1))
            val w = (widthDp * d).toInt().coerceAtLeast(8)
            val h = (heightDp * d).toInt().coerceAtLeast(8)
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val radius = corner.coerceIn(14, 32) * d
            val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = panel; style = Paint.Style.FILL }
            canvas.drawRoundRect(0f, 0f, w.toFloat(), h.toFloat(), radius, radius, fill)
            if (headerDp > 0) {
                val clip = Path().apply {
                    addRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), radius, radius, Path.Direction.CW)
                }
                val bottom = minOf(headerDp * d, h.toFloat())
                val header = Path().apply {
                    moveTo(0f, 0f)
                    lineTo(w.toFloat(), 0f)
                    lineTo(w.toFloat(), bottom - 4f * d)
                    cubicTo(w * 0.7f, bottom + 2f * d, w * 0.4f, bottom - 10f * d, 0f, bottom - 3f * d)
                    close()
                }
                canvas.save()
                canvas.clipPath(clip)
                canvas.drawPath(header, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = accent })
                canvas.restore()
            }
            val edge = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = mix(panel, accent, 0.14f); style = Paint.Style.STROKE; strokeWidth = 1f * d }
            canvas.drawRoundRect(d, d, w - d, h - d, radius - d, radius - d, edge)
            return bitmap
        }

        private fun bubbleBitmap(context: Context, widthDp: Int, heightDp: Int, fill: Int): Bitmap {
            val d = minOf(context.resources.displayMetrics.density, 2f)
            val w = (widthDp * d).toInt().coerceAtLeast(8)
            val h = (heightDp * d).toInt().coerceAtLeast(8)
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = fill }
            val inset = 7f * d
            canvas.drawRoundRect(inset, 0f, w.toFloat(), h.toFloat(), 20f * d, 20f * d, paint)
            val tail = Path().apply {
                moveTo(inset + 4f * d, h * 0.60f)
                quadTo(inset, h * 0.84f, 0f, h * 0.82f)
                quadTo(inset + 4f * d, h * 0.96f, inset + 13f * d, h * 0.78f)
                close()
            }
            canvas.drawPath(tail, paint)
            return bitmap
        }

        /// Small secondary surface or action tile. Kept bounded for RemoteViews.
        fun surfaceBitmap(context: Context, widthDp: Int, heightDp: Int, fillColor: Int, corner: Float): Bitmap {
            val d = minOf(context.resources.displayMetrics.density, 2f)
            val w = (widthDp * d).toInt().coerceIn(8, 800)
            val h = (heightDp * d).toInt().coerceIn(8, 200)
            val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val radius = corner * d
            val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = fillColor; style = Paint.Style.FILL }
            canvas.drawRoundRect(0f, 0f, w.toFloat(), h.toFloat(), radius, radius, fill)
            return bitmap
        }

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            listOf(DeadlinesWidget(), TherapyWidget(), AnimalsWidget(), QuickWidget(), StatsWidget()).forEach {
                it.onUpdate(context, manager, manager.getAppWidgetIds(ComponentName(context, it.javaClass)))
            }
        }
    }
}

class DeadlinesWidget : BauWidgetProvider("deadlines", R.drawable.bau_widget_muffin_deadlines, R.string.bau_widget_deadlines, list = true)
class TherapyWidget : BauWidgetProvider("therapy", R.drawable.bau_widget_muffin_therapy, R.string.bau_widget_therapy, list = true)
class AnimalsWidget : BauWidgetProvider("muffin", R.drawable.bau_widget_muffin_muffin, R.string.bau_widget_muffin)
class StatsWidget : BauWidgetProvider("stats", R.drawable.bau_widget_muffin_stats, R.string.bau_widget_stats)
class QuickWidget : BauWidgetProvider("quick", R.drawable.bau_widget_muffin_quick, R.string.bau_widget_quick)
