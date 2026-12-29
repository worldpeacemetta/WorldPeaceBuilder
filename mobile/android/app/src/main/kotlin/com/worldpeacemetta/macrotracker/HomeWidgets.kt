package com.worldpeacemetta.macrotracker

import android.app.Activity
import android.app.AlarmManager
import android.app.AlertDialog
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.widget.RemoteViews
import android.widget.SeekBar
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

enum class HomeWidgetFormat(val energy: Boolean, val width: Int, val height: Int) {
    LOG_SQUARE(false, 148, 148),
    LOG_STRIP(false, 148, 64),
    ENERGY_WIDE(true, 320, 148),
    ENERGY_SQUARE(true, 148, 148),
    ENERGY_STRIP(true, 320, 64);

    val usesSnapshot get() = this != LOG_STRIP
}

class LogFoodWidget : HomeWidgetProvider(HomeWidgetFormat.LOG_SQUARE)
class LogFoodCompactWidget : HomeWidgetProvider(HomeWidgetFormat.LOG_STRIP)
class DailyEnergyWidget : HomeWidgetProvider(HomeWidgetFormat.ENERGY_WIDE)
class DailyEnergySquareWidget : HomeWidgetProvider(HomeWidgetFormat.ENERGY_SQUARE)
class DailyEnergyCompactWidget : HomeWidgetProvider(HomeWidgetFormat.ENERGY_STRIP)

abstract class HomeWidgetProvider(private val format: HomeWidgetFormat) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { HomeWidgets.update(context, manager, it, format) }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle,
    ) {
        HomeWidgets.update(context, manager, id, format)
    }

    override fun onDisabled(context: Context) {
        if (format.usesSnapshot) HomeWidgets.cancelRolloverIfIdle(context)
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        val editor = HomeWidgets.preferences(context).edit()
        ids.forEach { editor.remove("theme.$it").remove("transparency.$it") }
        editor.apply()
    }

    override fun onRestored(context: Context, oldIds: IntArray, newIds: IntArray) {
        val prefs = HomeWidgets.preferences(context)
        val editor = prefs.edit()
        oldIds.zip(newIds).forEach { (old, new) ->
            editor.putString("theme.$new", prefs.getString("theme.$old", "system"))
            editor.putInt("transparency.$new", prefs.getInt("transparency.$old", 0))
            editor.remove("theme.$old").remove("transparency.$old")
        }
        editor.apply()
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_DATE_CHANGED, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED,
            HomeWidgets.ROLLOVER_ACTION -> HomeWidgets.refresh(context, snapshotOnly = true)
            Intent.ACTION_MY_PACKAGE_REPLACED, Intent.ACTION_CONFIGURATION_CHANGED -> {
                val manager = AppWidgetManager.getInstance(context)
                val component = ComponentName(context, javaClass)
                onUpdate(context, manager, manager.getAppWidgetIds(component))
            }
        }
    }
}

object HomeWidgets {
    const val LOG_ACTION = "com.worldpeacemetta.macrotracker.widget.LOG_FOOD"
    const val ENERGY_ACTION = "com.worldpeacemetta.macrotracker.widget.DAILY_ENERGY"
    const val ROLLOVER_ACTION = "com.worldpeacemetta.macrotracker.widget.ROLLOVER"

    private val formats = mapOf(
        LogFoodWidget::class.java.name to HomeWidgetFormat.LOG_SQUARE,
        LogFoodCompactWidget::class.java.name to HomeWidgetFormat.LOG_STRIP,
        DailyEnergyWidget::class.java.name to HomeWidgetFormat.ENERGY_WIDE,
        DailyEnergySquareWidget::class.java.name to HomeWidgetFormat.ENERGY_SQUARE,
        DailyEnergyCompactWidget::class.java.name to HomeWidgetFormat.ENERGY_STRIP,
    )

    fun formatFor(provider: ComponentName?) = provider?.className?.let(formats::get)

    private fun rolloverIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, 0, Intent(context, DailyEnergyWidget::class.java).setAction(ROLLOVER_ACTION),
        PendingIntent.FLAG_IMMUTABLE,
    )

    private fun scheduleRollover(context: Context) {
        val midnight = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        context.getSystemService(AlarmManager::class.java)
            ?.set(AlarmManager.RTC, midnight.timeInMillis, rolloverIntent(context))
    }

    fun cancelRolloverIfIdle(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val hasEnergyWidgets = formats.any { (provider, format) ->
            format.usesSnapshot && manager.getAppWidgetIds(ComponentName(context, provider)).isNotEmpty()
        }
        if (!hasEnergyWidgets) {
            context.getSystemService(AlarmManager::class.java)?.cancel(rolloverIntent(context))
        }
    }

    fun preferences(context: Context) =
        context.getSharedPreferences("atable_home_widgets", Context.MODE_PRIVATE)

    fun publish(context: Context, snapshot: Map<*, *>) {
        val json = JSONObject()
        snapshot.forEach { (key, value) ->
            if (key is String) {
                if (value is Number && !value.toDouble().isFinite()) json.put(key, 0)
                else json.put(key, value)
            }
        }
        preferences(context).edit().putString("snapshot", json.toString())
            .putString("language", json.optString("language")).apply()
        refresh(context)
    }

    fun clear(context: Context) {
        preferences(context).edit().remove("snapshot").apply()
        refresh(context)
    }

    fun refresh(context: Context, snapshotOnly: Boolean = false) {
        val manager = AppWidgetManager.getInstance(context)
        for ((provider, format) in formats) {
            if (snapshotOnly && !format.usesSnapshot) continue
            manager.getAppWidgetIds(ComponentName(context, provider)).forEach {
                update(context, manager, it, format)
            }
        }
    }

    fun update(context: Context, manager: AppWidgetManager, id: Int, format: HomeWidgetFormat) {
        val prefs = preferences(context)
        val dark = when (prefs.getString("theme.$id", "system")) {
            "dark" -> true
            "light" -> false
            else -> context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
                Configuration.UI_MODE_NIGHT_YES
        }
        val french = prefs.getString("language", Locale.getDefault().language) == "fr"
        val json = prefs.getString("snapshot", null)?.let { JSONObject(it) }
            ?.takeIf { it.optString("date") == SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date()) }
        val options = manager.getAppWidgetOptions(id)
        val landscape = context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val widthKey = if (landscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
            else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
        val heightKey = if (landscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
            else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
        val width = options.getInt(widthKey).takeIf { it > 0 } ?: format.width
        val height = options.getInt(heightKey).takeIf { it > 0 } ?: format.height
        val artwork = HomeWidgetArtwork(context, dark, french, width, height,
            prefs.getInt("transparency.$id", 0).coerceIn(0, 100))
        val intent = Intent(context, MainActivity::class.java)
            .setAction(if (format.energy) ENERGY_ACTION else LOG_ACTION)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(context, id, intent, PendingIntent.FLAG_IMMUTABLE)
        val view = RemoteViews(context.packageName, R.layout.home_widget)
        view.setImageViewBitmap(R.id.widget_artwork, artwork.render(format, json))
        view.setContentDescription(R.id.widget_artwork, artwork.description(format, json))
        view.setOnClickPendingIntent(R.id.widget_artwork, tap)
        manager.updateAppWidget(id, view)
        if (format.usesSnapshot) scheduleRollover(context)
    }
}

class HomeWidgetThemeActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        val result = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
        setResult(RESULT_CANCELED, result)
        val manager = AppWidgetManager.getInstance(this)
        val provider = manager.getAppWidgetInfo(id)?.provider
        val format = HomeWidgets.formatFor(provider)
        if (provider?.packageName != packageName || format == null) {
            finish()
            return
        }
        val themes = listOf("system", "light", "dark")
        val current = HomeWidgets.preferences(this).getString("theme.$id", "system")
        val night = resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES
        val dialogTheme = if (night) android.R.style.Theme_DeviceDefault_Dialog_Alert
            else android.R.style.Theme_DeviceDefault_Light_Dialog_Alert
        var choice = themes.indexOf(current).coerceAtLeast(0)
        val label = TextView(this)
        val slider = SeekBar(this).apply {
            max = 100
            progress = HomeWidgets.preferences(context).getInt("transparency.$id", 0)
        }
        fun display(value: Int) {
            label.text = getString(R.string.widget_transparency, value)
            slider.contentDescription = label.text
        }
        display(slider.progress)
        slider.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(view: SeekBar, value: Int, user: Boolean) = display(value)
            override fun onStartTrackingTouch(view: SeekBar) {}
            override fun onStopTrackingTouch(view: SeekBar) {}
        })
        val controls = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val inset = (20 * resources.displayMetrics.density).toInt()
            setPadding(inset, inset, inset, inset)
            addView(label)
            addView(slider)
        }
        AlertDialog.Builder(this, dialogTheme)
            .setView(controls)
            .setTitle(R.string.widget_appearance)
            .setSingleChoiceItems(
                arrayOf(getString(R.string.widget_system), getString(R.string.widget_light),
                    getString(R.string.widget_dark)),
                choice,
            ) { _, selected -> choice = selected }
            .setPositiveButton(android.R.string.ok) { _, _ ->
                HomeWidgets.preferences(this).edit().putString("theme.$id", themes[choice])
                    .putInt("transparency.$id", slider.progress).apply()
                HomeWidgets.update(this, manager, id, format)
                setResult(RESULT_OK, result)
                finish()
            }
            .setNegativeButton(android.R.string.cancel) { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .show()
    }
}
