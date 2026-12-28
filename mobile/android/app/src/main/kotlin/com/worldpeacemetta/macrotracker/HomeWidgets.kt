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
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

class LogFoodWidget : HomeWidgetProvider(false)
class DailyEnergyWidget : HomeWidgetProvider(true)

abstract class HomeWidgetProvider(private val energy: Boolean) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { HomeWidgets.update(context, manager, it, energy) }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle,
    ) {
        HomeWidgets.update(context, manager, id, energy)
    }

    override fun onDisabled(context: Context) {
        if (energy) HomeWidgets.cancelRollover(context)
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        val editor = HomeWidgets.preferences(context).edit()
        ids.forEach { editor.remove("theme.$it") }
        editor.apply()
    }

    override fun onRestored(context: Context, oldIds: IntArray, newIds: IntArray) {
        val prefs = HomeWidgets.preferences(context)
        val editor = prefs.edit()
        oldIds.zip(newIds).forEach { (old, new) ->
            editor.putString("theme.$new", prefs.getString("theme.$old", "system"))
            editor.remove("theme.$old")
        }
        editor.apply()
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_DATE_CHANGED, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_MY_PACKAGE_REPLACED, Intent.ACTION_CONFIGURATION_CHANGED,
            HomeWidgets.ROLLOVER_ACTION -> {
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

    fun cancelRollover(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(rolloverIntent(context))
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

    fun refresh(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for ((provider, energy) in listOf(
            LogFoodWidget::class.java to false, DailyEnergyWidget::class.java to true,
        )) {
            manager.getAppWidgetIds(ComponentName(context, provider)).forEach {
                update(context, manager, it, energy)
            }
        }
    }

    fun update(context: Context, manager: AppWidgetManager, id: Int, energy: Boolean) {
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
        val width = options.getInt(widthKey, if (energy) 320 else 148)
            .takeIf { it > 0 } ?: if (energy) 320 else 148
        val height = options.getInt(heightKey, 148).takeIf { it > 0 } ?: 148
        val artwork = HomeWidgetArtwork(context, dark, french, width, height)
        val intent = Intent(context, MainActivity::class.java)
            .setAction(if (energy) ENERGY_ACTION else LOG_ACTION)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val tap = PendingIntent.getActivity(context, id, intent, PendingIntent.FLAG_IMMUTABLE)
        val view = RemoteViews(context.packageName, R.layout.home_widget)
        view.setImageViewBitmap(R.id.widget_artwork, artwork.render(energy, json))
        view.setContentDescription(R.id.widget_artwork, artwork.description(energy, json))
        view.setOnClickPendingIntent(R.id.widget_artwork, tap)
        manager.updateAppWidget(id, view)
        if (energy) scheduleRollover(context)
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
        if (provider?.packageName != packageName || provider.className !in
            listOf(LogFoodWidget::class.java.name, DailyEnergyWidget::class.java.name)) {
            finish()
            return
        }
        val themes = listOf("system", "light", "dark")
        val current = HomeWidgets.preferences(this).getString("theme.$id", "system")
        val night = resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES
        val dialogTheme = if (night) android.R.style.Theme_DeviceDefault_Dialog_Alert
            else android.R.style.Theme_DeviceDefault_Light_Dialog_Alert
        AlertDialog.Builder(this, dialogTheme)
            .setTitle(R.string.widget_appearance)
            .setSingleChoiceItems(
                arrayOf(getString(R.string.widget_system), getString(R.string.widget_light),
                    getString(R.string.widget_dark)),
                themes.indexOf(current),
            ) { dialog, selected ->
                HomeWidgets.preferences(this).edit().putString("theme.$id", themes[selected]).apply()
                HomeWidgets.update(this, manager, id, provider.className == DailyEnergyWidget::class.java.name)
                setResult(RESULT_OK, result)
                dialog.dismiss()
                finish()
            }
            .setNegativeButton(android.R.string.cancel) { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .show()
    }
}
