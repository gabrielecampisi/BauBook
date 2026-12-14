package it.dogapp.dog_app

import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Shader
import android.util.Base64
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Shared by the header and list so both display the same local day. */
internal fun widgetListSection(snapshot: JSONObject, kind: String): JSONObject? =
    when (kind) {
        "therapy" -> {
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            snapshot.optJSONObject("therapyDays")?.optJSONObject(today)
        }
        "animals", "deadlines" -> snapshot.optJSONObject(kind)
        else -> null
    }

/// Liste scorrevoli dei widget animali, scadenze e terapie, dalla proiezione locale.
class BauAnimalsWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        ListFactory(applicationContext, intent.getStringExtra("kind") ?: "animals", intent.getBooleanExtra("wide", true))

    private class ListFactory(private val context: Context, private val kind: String, private val wide: Boolean) : RemoteViewsFactory {
        private var snapshot = JSONObject()
        private var rows: List<JSONObject> = emptyList()
        private var nameInk = 0xff51291d.toInt()
        private var subInk = 0xff51291d.toInt()
        private var accent = 0xff176abb.toInt()

        override fun onCreate() = load()

        override fun onDataSetChanged() = load()

        override fun onDestroy() = Unit

        private fun load() {
            snapshot = runCatching {
                JSONObject(
                    context.getSharedPreferences("baubook_widgets", Context.MODE_PRIVATE)
                        .getString("snapshot", "{}") ?: "{}"
                )
            }.getOrDefault(JSONObject())
            if (!snapshot.optBoolean("enabled") || !snapshot.optBoolean("details") ||
                snapshot.optLong("expires") <= System.currentTimeMillis()) {
                rows = emptyList()
                return
            }
            rows = widgetListSection(snapshot, kind)?.optJSONArray("rows")?.let { array ->
                (0 until array.length()).mapNotNull { array.optJSONObject(it) }
            } ?: emptyList()
            val colors = snapshot.optJSONObject("colors") ?: JSONObject()
            val ink = colors.optLong("panelInk", 0xff51291d.toLong()).toInt()
            nameInk = ink
            subInk = ink
            accent = colors.optLong("accent", 0xff176abb.toLong()).toInt()
        }

        override fun getViewAt(position: Int): RemoteViews? {
            val row = rows.getOrNull(position) ?: return null
            val split = kind == "therapy" && wide
            val views = RemoteViews(context.packageName, if (split) R.layout.bau_widget_therapy_item else R.layout.bau_widget_animal_item)
            val labels = snapshot.optJSONObject("labels") ?: JSONObject()
            val name = row.optString("name", row.optString("title"))
            val description = row.optString("description", row.optString("subtitle"))
            val therapy = kind == "therapy"
            val now = java.util.Calendar.getInstance()
            val minute = now.get(java.util.Calendar.HOUR_OF_DAY) * 60 + now.get(java.util.Calendar.MINUTE)
            val done = row.optBoolean("done")
            val days = if (row.has("dueDay")) runCatching {
                java.time.temporal.ChronoUnit.DAYS.between(java.time.LocalDate.now(), java.time.LocalDate.parse(row.optString("dueDay"))).toInt()
            }.getOrDefault(row.optInt("days")) else row.optInt("days")
            val status = if (therapy) when {
                done -> "completed"
                minute > row.optInt("lastMinutes", 1440) -> "late"
                minute >= row.optInt("minutes", 1440) -> "scheduled"
                else -> "planned"
            } else when { days < 0 -> "late"; days <= 3 -> "scheduled"; else -> "completed" }
            val badge = row.optString("badge", row.optString("subtitle"))
            val badgeText = if (therapy && !split) "$badge\n${labels.optString(status)}" else badge
            val colors = when (status) {
                "late" -> 0xffffdddd.toInt() to 0xff982621.toInt()
                "scheduled" -> 0xffffe3bd.toInt() to 0xff884000.toInt()
                "completed" -> 0xffdcefe0.toInt() to 0xff145a32.toInt()
                else -> 0xffe8e9eb.toInt() to 0xff343b44.toInt()
            }
            views.setTextViewText(R.id.bau_animal_name, name)
            views.setTextViewText(R.id.bau_animal_sub, if (therapy) description else listOf(description, row.optString("relative")).filter { it.isNotBlank() }.joinToString(" · "))
            views.setTextColor(R.id.bau_animal_name, nameInk)
            views.setTextColor(R.id.bau_animal_sub, subInk)
            views.setTextViewText(R.id.bau_badge, badgeText)
            views.setTextColor(R.id.bau_badge, colors.second)
            views.setImageViewBitmap(R.id.bau_badge_bg, BauWidgetProvider.surfaceBitmap(context, if (split) 52 else 84, 38, colors.first, 11f))
            val statusIcon = when (status) {
                "completed" -> R.drawable.bau_widget_ic_check
                "late" -> R.drawable.bau_widget_ic_alert
                else -> R.drawable.bau_widget_ic_clock
            }
            if (split) {
                views.setTextViewText(R.id.bau_therapy_status, labels.optString(status))
                views.setTextColor(R.id.bau_therapy_status, BauWidgetProvider.readable(snapshot.optJSONObject("colors")?.optLong("panel", 0xfffbf6ea.toLong())?.toInt() ?: 0xfffbf6ea.toInt(), colors.second))
                views.setImageViewResource(R.id.bau_therapy_status_icon, statusIcon)
                views.setInt(R.id.bau_therapy_status_icon, "setColorFilter", BauWidgetProvider.readable(snapshot.optJSONObject("colors")?.optLong("panel", 0xfffbf6ea.toLong())?.toInt() ?: 0xfffbf6ea.toInt(), colors.second))
            } else {
                views.setImageViewBitmap(R.id.bau_avatar_status_bg, BauWidgetProvider.surfaceBitmap(context, 17, 17, colors.first, 9f))
                views.setImageViewResource(R.id.bau_avatar_status, statusIcon)
                views.setInt(R.id.bau_avatar_status, "setColorFilter", colors.second)
            }
            // A real animal photo, if allowed and available. Otherwise use the official mascot.
            val animalId = row.optString("id")
            val photo = snapshot.optJSONObject("photos")?.optString(animalId).orEmpty().ifEmpty { row.optString("photo") }
            views.setImageViewResource(R.id.bau_animal_photo, if (row.optBoolean("cat")) R.drawable.bau_widget_paw_cat else R.drawable.bau_widget_paw_dog)
            if (photo.isNotEmpty() && snapshot.optBoolean("details")) {
                val bitmap = runCatching { val bytes = Base64.decode(photo, Base64.DEFAULT); BitmapFactory.decodeByteArray(bytes, 0, bytes.size) }.getOrNull()
                if (bitmap != null) {
                    val size = minOf(bitmap.width, bitmap.height)
                    val square = Bitmap.createScaledBitmap(bitmap, size, size, true)
                    val round = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { shader = BitmapShader(square, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP) }
                    Canvas(round).drawCircle(size / 2f, size / 2f, size / 2f, paint)
                    views.setImageViewBitmap(R.id.bau_animal_photo, round)
                }
            }
            if (animalId.isNotEmpty()) {
                views.setOnClickFillInIntent(R.id.bau_animal_row, Intent().putExtra("bau_widget_action", if (therapy) "therapyDetail" else "deadlineDetail").putExtra("bau_widget_animal", animalId).putExtra("bau_widget_entry", row.optString("entryId")))
                views.setOnClickFillInIntent(R.id.bau_animal_photo, Intent().putExtra("bau_widget_action", "animals").putExtra("bau_widget_animal", animalId))
            }
            return views
        }

        override fun getCount() = rows.size

        override fun getLoadingView(): RemoteViews? = null

        override fun getViewTypeCount() = 1

        override fun getItemId(position: Int) = position.toLong()

        override fun hasStableIds() = false
    }
}
