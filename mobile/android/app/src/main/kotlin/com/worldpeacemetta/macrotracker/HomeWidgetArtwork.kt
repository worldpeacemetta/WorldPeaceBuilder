package com.worldpeacemetta.macrotracker

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import org.json.JSONObject
import java.text.NumberFormat
import java.util.Locale
import kotlin.math.abs
import kotlin.math.min
import kotlin.math.roundToInt

internal class HomeWidgetArtwork(
    private val context: Context,
    private val dark: Boolean,
    private val french: Boolean,
    private val width: Int,
    private val height: Int,
) {
    private val ink = color("#30271F", "#F5E7D7")
    private val muted = color("#69594C", "#D0B6A1")
    private val accent = color("#A93625", "#F39579")
    private val track = color("#E6D7C3", "#594337")
    private val serif = Typeface.createFromAsset(
        context.assets, "flutter_assets/assets/at_table/InstrumentSerif-Regular.ttf",
    )
    private val sans = Typeface.create("sans-serif", Typeface.NORMAL)
    private val strong = Typeface.create("sans-serif-medium", Typeface.NORMAL)
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val numbers = NumberFormat.getIntegerInstance(if (french) Locale.FRANCE else Locale.ENGLISH)
    private val logTitle = if (french) "Enregistrer un aliment" else "Log food"
    private val energyTitle = if (french) "Énergie du jour" else "Daily energy"
    private val emptyTitle = if (french) "Ouvrir À Table pour actualiser" else "Open À Table to refresh"

    private data class Macro(val label: String, val key: String, val color: Int)

    private val macros = listOf(
        Macro(if (french) "Protéines" else "Protein", "protein", color("#536846", "#B2CC97")),
        Macro(if (french) "Glucides" else "Carbs", "carbs", color("#863D54", "#F0A9BF")),
        Macro(if (french) "Lipides" else "Fat", "fat", color("#99571F", "#E3AE69")),
    )

    fun render(energy: Boolean, snapshot: JSONObject?): Bitmap {
        val scale = min(context.resources.displayMetrics.density, 2f)
        val bitmap = Bitmap.createBitmap(
            (width * scale).roundToInt().coerceIn(1, 960),
            (height * scale).roundToInt().coerceIn(1, 420),
            Bitmap.Config.ARGB_8888,
        )
        val canvas = Canvas(bitmap)
        canvas.scale(bitmap.width.toFloat() / width, bitmap.height.toFloat() / height)
        val bounds = RectF(0.5f, 0.5f, width - 0.5f, height - 0.5f)
        val radius = min(26f, min(width, height) * 0.19f)
        // The three stops are the navigation bar's reflection colors composited
        // over its glass tint. RemoteViews cannot blur the launcher's wallpaper.
        paint.shader = LinearGradient(
            0f, 0f, 0f, height.toFloat(),
            intArrayOf(
                color("#C0FEF8ED", "#CA685049"),
                color("#6BF9EDE0", "#BE3C2C29"),
                color("#A0FDF6EB", "#C34C332B"),
            ),
            floatArrayOf(0f, 0.44f, 1f), Shader.TileMode.CLAMP,
        )
        canvas.drawRoundRect(bounds, radius, radius, paint)
        paint.shader = null
        paint.color = color("#DCFFFAF0", "#66FFD9C3")
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 1f
        canvas.drawRoundRect(bounds, radius, radius, paint)
        paint.style = Paint.Style.FILL
        if (energy) {
            val fit = min(1.15f, min(width / 275f, height / 142f))
            val designWidth = width / fit
            canvas.translate(0f, (height - 142f * fit) / 2f)
            canvas.scale(fit, fit)
            drawEnergy(canvas, designWidth, snapshot)
        } else {
            val fit = min(width, height) / 148f
            canvas.translate((width - 148f * fit) / 2f, (height - 148f * fit) / 2f)
            canvas.scale(fit, fit)
            drawLog(canvas)
        }
        return bitmap
    }

    private fun drawLog(canvas: Canvas) {
        paint.color = accent
        canvas.drawCircle(33f, 33f, 19f, paint)
        paint.color = color("#FFFFFF", "#35170F")
        paint.strokeWidth = 2f
        paint.strokeCap = Paint.Cap.ROUND
        canvas.drawLine(27f, 33f, 39f, 33f, paint)
        canvas.drawLine(33f, 27f, 33f, 39f, paint)
        val logoBounds = RectF(102f, 14f, 134f, 46f)
        val logo = BitmapFactory.decodeResource(context.resources, R.drawable.ic_launcher_artwork)
        canvas.save()
        val path = Path().apply { addRoundRect(logoBounds, 8f, 8f, Path.Direction.CW) }
        canvas.clipPath(path)
        canvas.drawBitmap(logo, null, logoBounds, paint)
        canvas.restore()
        if (french) {
            text(canvas, "Enregistrer", 14f, 107f, 29f, ink, serif)
            text(canvas, "un aliment", 14f, 133f, 29f, ink, serif)
        } else {
            text(canvas, logTitle, 14f, 133f, 32f, ink, serif)
        }
    }

    private fun drawEnergy(canvas: Canvas, width: Float, snapshot: JSONObject?) {
        val right = width - 15f
        text(canvas, energyTitle, 15f, 25f, 12f, muted, strong)
        if (snapshot == null) {
            text(canvas, emptyTitle, 15f, 80f, 13f, ink, strong)
            return
        }
        val mode = modeLabel(snapshot)
        val modeColor = when (snapshot.optString("mode")) {
            "Train Day" -> macros[0].color
            "Rest Day" -> accent
            "Bulking" -> color("#8F5A06", "#FBBF24")
            "Cutting" -> macros[2].color
            else -> muted
        }
        paint.typeface = strong
        paint.textSize = 10f
        val pill = RectF(right - paint.measureText(mode) - 30f, 11f, right, 30f)
        paint.color = alpha(modeColor, 0.15f)
        canvas.drawRoundRect(pill, 10f, 10f, paint)
        paint.color = alpha(modeColor, 0.50f)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 1f
        canvas.drawRoundRect(pill, 10f, 10f, paint)
        paint.style = Paint.Style.FILL
        text(canvas, modeIcon(snapshot), pill.left + 7f, 24f, 10f, modeColor, sans)
        text(canvas, mode, pill.left + 20f, 24f, 10f, modeColor, strong)

        val calories = amount(snapshot, "kcal")
        val goal = amount(snapshot, "kcalGoal")
        val number = numbers.format(calories)
        val numberWidth = text(canvas, number, 15f, 64f, 41f, ink, serif)
        val goalLabel = if (goal > 0) {
            (if (french) "sur " else "of ") + numbers.format(goal) + " kcal"
        } else "kcal"
        text(canvas, goalLabel, 19f + numberWidth, 64f, 10f, muted, sans)
        val delta = goal - calories
        if (goal > 0) {
            val remaining = when {
                delta == 0 -> if (french) "Objectif atteint" else "Goal reached"
                delta > 0 -> numbers.format(delta) + if (french) " kcal restantes" else " kcal remaining"
                else -> numbers.format(abs(delta)) + if (french) " kcal en plus" else " kcal above goal"
            }
            text(canvas, remaining, right, 50f, 10f, accent, strong, alignRight = true)
        }
        progress(canvas, 15f, right, 73f, calories, goal, accent)
        macros.forEachIndexed { index, macro ->
            val y = 93f + index * 17f
            val actual = amount(snapshot, macro.key)
            val target = amount(snapshot, macro.key + "Goal")
            text(canvas, macro.label, 15f, y, 11f, ink, sans)
            progress(canvas, 83f, right - 83f, y - 6f, actual, target, macro.color)
            text(canvas, quantity(actual, target), right, y, 11f, ink, strong, alignRight = true)
        }
    }

    private fun progress(canvas: Canvas, left: Float, right: Float, y: Float, actual: Int, goal: Int, tint: Int) {
        paint.color = track
        canvas.drawRoundRect(left, y, right, y + 4f, 3f, 3f, paint)
        if (goal > 0 && actual > 0) {
            paint.color = tint
            val ratio = (actual.toFloat() / goal).coerceIn(0f, 1f)
            canvas.drawRoundRect(left, y, left + (right - left) * ratio, y + 4f, 3f, 3f, paint)
        }
    }

    private fun text(
        canvas: Canvas, label: String, x: Float, y: Float, size: Float, tint: Int,
        face: Typeface, alignRight: Boolean = false,
    ): Float {
        paint.color = tint
        paint.textSize = size
        paint.typeface = face
        paint.textAlign = if (alignRight) Paint.Align.RIGHT else Paint.Align.LEFT
        canvas.drawText(label, x, y, paint)
        return paint.measureText(label)
    }

    private fun modeLabel(snapshot: JSONObject): String {
        val mode = snapshot.optString("mode")
        if (!french) return mode
        return when (mode) {
            "Train Day" -> "Entraînement"
            "Rest Day" -> "Repos"
            "Bulking" -> "Prise de masse"
            "Cutting" -> "Sèche"
            else -> mode
        }
    }

    private fun modeIcon(snapshot: JSONObject) = when (snapshot.optString("mode")) {
        "Train Day" -> "✦"
        "Rest Day" -> "☾"
        "Bulking" -> "↑"
        "Cutting" -> "↓"
        else -> "⚖"
    }

    fun description(energy: Boolean, snapshot: JSONObject?): String {
        if (!energy) return logTitle
        if (snapshot == null) return "$energyTitle. $emptyTitle"
        val kcal = amount(snapshot, "kcal")
        val goal = amount(snapshot, "kcalGoal")
        val energyValue = if (goal > 0) "${numbers.format(kcal)} / ${numbers.format(goal)} kcal"
            else "${numbers.format(kcal)} kcal"
        val macroValues = macros.joinToString(". ") {
            "${it.label} ${quantity(amount(snapshot, it.key), amount(snapshot, it.key + "Goal"))}"
        }
        return "$energyTitle. ${modeLabel(snapshot)}. $energyValue. $macroValues"
    }

    private fun amount(snapshot: JSONObject, key: String) = snapshot.optDouble(key, 0.0).roundToInt()

    private fun quantity(actual: Int, goal: Int) =
        if (goal > 0) "${numbers.format(actual)} / ${numbers.format(goal)} g" else "${numbers.format(actual)} g"

    private fun color(light: String, night: String) = Color.parseColor(if (dark) night else light)

    private fun alpha(color: Int, opacity: Float) =
        (color and 0x00ffffff) or ((255 * opacity).roundToInt() shl 24)
}
