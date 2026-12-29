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
    private val transparency: Int = 0,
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

    fun render(format: HomeWidgetFormat, snapshot: JSONObject?): Bitmap {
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
                color("#FEF8ED", "#685049"),
                color("#F9EDE0", "#3C2C29"),
                color("#FDF6EB", "#4C332B"),
            ),
            floatArrayOf(0f, 0.44f, 1f), Shader.TileMode.CLAMP,
        )
        paint.alpha = 255 * (100 - transparency) / 100
        canvas.drawRoundRect(bounds, radius, radius, paint)
        paint.shader = null
        paint.color = color("#DCFFFAF0", "#66FFD9C3")
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 1f
        paint.alpha = paint.alpha * (100 - transparency) / 100
        canvas.drawRoundRect(bounds, radius, radius, paint)
        paint.style = Paint.Style.FILL
        if (format == HomeWidgetFormat.ENERGY_WIDE) {
            val fit = min(1.15f, min(width / 275f, height / 142f))
            canvas.translate(0f, (height - 142f * fit) / 2f)
            canvas.scale(fit, fit)
            drawEnergy(canvas, width / fit, snapshot)
        } else {
            val fit = min(width.toFloat() / format.width, height.toFloat() / format.height)
            canvas.translate((width - format.width * fit) / 2f, (height - format.height * fit) / 2f)
            canvas.scale(fit, fit)
            when (format) {
                HomeWidgetFormat.LOG_SQUARE -> drawLog(canvas, snapshot)
                HomeWidgetFormat.LOG_STRIP -> drawLogStrip(canvas)
                HomeWidgetFormat.ENERGY_SQUARE -> drawEnergySquare(canvas, snapshot)
                HomeWidgetFormat.ENERGY_STRIP -> drawEnergyStrip(canvas, snapshot)
                HomeWidgetFormat.ENERGY_WIDE -> Unit
            }
        }
        return bitmap
    }

    private fun drawLog(canvas: Canvas, snapshot: JSONObject?) {
        plus(canvas, 28f, 32f, 16f)
        if (french) {
            text(canvas, "Enregistrer", 52f, 30f, 20f, ink, serif, maxWidth = 85f)
            text(canvas, "un aliment", 52f, 49f, 20f, ink, serif, maxWidth = 85f)
        } else {
            text(canvas, logTitle, 52f, 40f, 25f, ink, serif, maxWidth = 85f)
        }
        if (snapshot == null) {
            text(canvas, if (french) "Ouvrir À Table" else "Open À Table", 12f, 89f, 13f, ink, strong)
            text(canvas, if (french) "pour actualiser" else "to refresh", 12f, 106f, 12f, muted, sans)
            return
        }
        val calories = amount(snapshot, "kcal")
        val goal = amount(snapshot, "kcalGoal")
        val energy = if (goal > 0) "${numbers.format(calories)} / ${numbers.format(goal)}"
            else numbers.format(calories)
        text(canvas, "kcal", 12f, 64f, 10f, ink, strong)
        text(canvas, energy, 136f, 64f, 10f, ink, strong, true, 94f)
        progress(canvas, 12f, 136f, 67f, calories, goal, accent)
        macros.forEachIndexed { index, macro ->
            val y = 85f + index * 21f
            val actual = amount(snapshot, macro.key)
            val target = amount(snapshot, macro.key + "Goal")
            text(canvas, macro.label, 12f, y, 10f, ink, sans, maxWidth = 54f)
            text(canvas, quantity(actual, target), 136f, y, 10f, ink, strong, true, 68f)
            progress(canvas, 12f, 136f, y + 3f, actual, target, macro.color)
        }
    }

    private fun drawLogStrip(canvas: Canvas) {
        plus(canvas, 24f, 32f, 15f)
        logo(canvas, RectF(116f, 20f, 140f, 44f))
        if (french) {
            text(canvas, "Enregistrer", 44f, 29f, 17f, ink, serif)
            text(canvas, "un aliment", 44f, 46f, 17f, ink, serif)
        } else {
            text(canvas, logTitle, 44f, 40f, 21f, ink, serif)
        }
    }

    private fun plus(canvas: Canvas, x: Float, y: Float, radius: Float) {
        paint.color = accent
        canvas.drawCircle(x, y, radius, paint)
        paint.color = color("#FFFFFF", "#35170F")
        paint.strokeWidth = 2f
        paint.strokeCap = Paint.Cap.ROUND
        canvas.drawLine(x - 6, y, x + 6, y, paint)
        canvas.drawLine(x, y - 6, x, y + 6, paint)
    }

    private fun logo(canvas: Canvas, bounds: RectF) {
        val bitmap = BitmapFactory.decodeResource(context.resources, R.drawable.ic_launcher_artwork)
        canvas.save()
        val path = Path().apply { addRoundRect(bounds, 8f, 8f, Path.Direction.CW) }
        canvas.clipPath(path)
        canvas.drawBitmap(bitmap, null, bounds, paint)
        canvas.restore()
    }

    private fun drawEnergySquare(canvas: Canvas, snapshot: JSONObject?) {
        if (snapshot == null) {
            text(canvas, if (french) "Ouvrir À Table" else "Open À Table", 11f, 76f, 13f, ink, strong)
            text(canvas, if (french) "pour actualiser" else "to refresh", 11f, 93f, 11f, muted, sans)
            return
        }
        drawMode(canvas, snapshot, right = 137f, top = 14f, compact = true)
        val calories = amount(snapshot, "kcal")
        val goal = amount(snapshot, "kcalGoal")
        val numberWidth = text(canvas, numbers.format(calories), 11f, 66f, 34f, ink, serif)
        val goalLabel = if (goal > 0) "/ ${numbers.format(goal)} kcal" else "kcal"
        text(canvas, goalLabel, 15f + numberWidth, 66f, 9f, muted, sans)
        progress(canvas, 11f, 137f, 74f, calories, goal, accent)
        macros.forEachIndexed { index, macro ->
            val y = 96f + index * 17f
            val actual = amount(snapshot, macro.key)
            val target = amount(snapshot, macro.key + "Goal")
            text(canvas, macro.label, 11f, y, 9f, ink, sans)
            text(canvas, quantity(actual, target), 137f, y, 9f, ink, strong, alignRight = true)
            progress(canvas, 11f, 137f, y + 3f, actual, target, macro.color)
        }
    }

    private fun drawEnergyStrip(canvas: Canvas, snapshot: JSONObject?) {
        text(canvas, energyTitle, 12f, 17f, 11f, muted, strong)
        if (snapshot == null) {
            text(canvas, emptyTitle, 12f, 43f, 13f, ink, strong)
            return
        }
        drawMode(canvas, snapshot, right = 308f, top = 5f, compact = true)
        val calories = amount(snapshot, "kcal")
        val goal = amount(snapshot, "kcalGoal")
        val numberWidth = text(canvas, numbers.format(calories), 12f, 44f, 29f, ink, serif)
        val goalLabel = if (goal > 0) "/ ${numbers.format(goal)} kcal" else "kcal"
        text(canvas, goalLabel, 16f + numberWidth, 44f, 9f, muted, sans)
        progress(canvas, 12f, 131f, 53f, calories, goal, accent)
        macros.forEachIndexed { index, macro ->
            val left = 144f + index * 56f
            val actual = amount(snapshot, macro.key)
            val target = amount(snapshot, macro.key + "Goal")
            text(canvas, macro.label, left, 33f, 9f, ink, sans, maxWidth = 52f)
            text(canvas, quantity(actual, target), left, 46f, 9f, ink, strong, maxWidth = 52f)
            progress(canvas, left, left + 52f, 53f, actual, target, macro.color)
        }
    }

    private fun drawEnergy(canvas: Canvas, width: Float, snapshot: JSONObject?) {
        val right = width - 15f
        text(canvas, energyTitle, 15f, 25f, 12f, muted, strong)
        if (snapshot == null) {
            text(canvas, emptyTitle, 15f, 80f, 13f, ink, strong)
            return
        }
        drawMode(canvas, snapshot, right, 11f)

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

    private fun drawMode(canvas: Canvas, snapshot: JSONObject, right: Float, top: Float, compact: Boolean = false) {
        val mode = modeLabel(snapshot)
        val modeColor = when (snapshot.optString("mode")) {
            "Train Day" -> macros[0].color
            "Rest Day" -> accent
            "Bulking" -> color("#8F5A06", "#FBBF24")
            "Cutting" -> macros[2].color
            else -> muted
        }
        paint.typeface = strong
        val size = if (compact) 9f else 10f
        val pillHeight = if (compact) 16f else 19f
        paint.textSize = size
        val pill = RectF(right - paint.measureText(mode) - 26f, top, right, top + pillHeight)
        paint.color = alpha(modeColor, 0.15f)
        canvas.drawRoundRect(pill, 10f, 10f, paint)
        paint.color = alpha(modeColor, 0.50f)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 1f
        canvas.drawRoundRect(pill, 10f, 10f, paint)
        paint.style = Paint.Style.FILL
        text(canvas, modeIcon(snapshot), pill.left + 6f, top + pillHeight - 5f, size, modeColor, sans)
        text(canvas, mode, pill.left + 17f, top + pillHeight - 5f, size, modeColor, strong)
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
        face: Typeface, alignRight: Boolean = false, maxWidth: Float = Float.POSITIVE_INFINITY,
    ): Float {
        paint.color = tint
        paint.textSize = size
        paint.typeface = face
        val width = paint.measureText(label)
        if (width > maxWidth) paint.textSize = size * maxWidth / width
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

    fun description(format: HomeWidgetFormat, snapshot: JSONObject?): String {
        if (format == HomeWidgetFormat.LOG_STRIP) return logTitle
        if (format == HomeWidgetFormat.LOG_SQUARE && snapshot == null) return "$logTitle. $emptyTitle"
        if (snapshot == null) return "$energyTitle. $emptyTitle"
        val kcal = amount(snapshot, "kcal")
        val goal = amount(snapshot, "kcalGoal")
        val energyValue = if (goal > 0) "${numbers.format(kcal)} / ${numbers.format(goal)} kcal"
            else "${numbers.format(kcal)} kcal"
        val macroValues = macros.joinToString(". ") {
            "${it.label} ${quantity(amount(snapshot, it.key), amount(snapshot, it.key + "Goal"))}"
        }
        if (!format.energy) return "$logTitle. $energyValue. $macroValues"
        return "$energyTitle. ${modeLabel(snapshot)}. $energyValue. $macroValues"
    }

    private fun amount(snapshot: JSONObject, key: String) = snapshot.optDouble(key, 0.0).roundToInt()

    private fun quantity(actual: Int, goal: Int) =
        if (goal > 0) "${numbers.format(actual)} / ${numbers.format(goal)} g" else "${numbers.format(actual)} g"

    private fun color(light: String, night: String) = Color.parseColor(if (dark) night else light)

    private fun alpha(color: Int, opacity: Float) =
        (color and 0x00ffffff) or ((255 * opacity).roundToInt() shl 24)
}
