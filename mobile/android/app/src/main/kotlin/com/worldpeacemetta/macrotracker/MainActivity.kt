package com.worldpeacemetta.macrotracker

import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.CancellationSignal
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null
    private var biometricRequest: CancellationSignal? = null

    override fun onDestroy() {
        biometricRequest?.cancel()
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == HomeWidgets.LOG_ACTION || intent.action == HomeWidgets.ENERGY_ACTION) {
            widgetChannel?.invokeMethod("widgetTapped", null)
        }
    }

    override fun onConfigurationChanged(newConfig: android.content.res.Configuration) {
        super.onConfigurationChanged(newConfig)
        HomeWidgets.refresh(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "atable/home_widgets")
            .also { channel ->
                channel.setMethodCallHandler { call, result ->
                    when (call.method) {
                        "takeAction" -> {
                            val action = when (intent.action) {
                                HomeWidgets.LOG_ACTION -> "log"
                                HomeWidgets.ENERGY_ACTION -> "energy"
                                else -> null
                            }
                            if (action != null) intent.action = null
                            result.success(action)
                        }
                        "publish" -> {
                            val snapshot = call.arguments as? Map<*, *>
                            if (snapshot == null) {
                                result.error("invalid_snapshot", "Expected widget data", null)
                            } else {
                                HomeWidgets.publish(this, snapshot)
                                result.success(null)
                            }
                        }
                        "clear" -> {
                            HomeWidgets.clear(this)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "atable/biometrics")
            .setMethodCallHandler { call, result ->
                if (call.method != "available" && call.method != "authenticate") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                val strong = BiometricManager.Authenticators.BIOMETRIC_STRONG
                val manager = getSystemService(Context.BIOMETRIC_SERVICE) as BiometricManager
                val available = manager.canAuthenticate(strong) == BiometricManager.BIOMETRIC_SUCCESS
                if (call.method == "available" || !available || biometricRequest != null) {
                    result.success(call.method == "available" && available)
                    return@setMethodCallHandler
                }
                val signal = CancellationSignal()
                biometricRequest = signal
                fun finish(success: Boolean) {
                    if (biometricRequest !== signal) return
                    biometricRequest = null
                    result.success(success)
                }
                try {
                    BiometricPrompt.Builder(this)
                        .setTitle(call.argument<String>("title") ?: getString(R.string.biometric_title))
                        .setAllowedAuthenticators(strong)
                        .setNegativeButton(call.argument<String>("cancel") ?: getString(R.string.biometric_cancel), mainExecutor) { _, _ -> finish(false) }
                        .build()
                        .authenticate(signal, mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
                            override fun onAuthenticationSucceeded(auth: BiometricPrompt.AuthenticationResult) {
                                finish(true)
                            }

                            override fun onAuthenticationError(code: Int, message: CharSequence) {
                                finish(false)
                            }
                        })
                } catch (_: IllegalStateException) {
                    finish(false)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "atable/updates")
            .setMethodCallHandler { call, result ->
                if (call.method != "installed") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageInfo(packageName, 0)
                @Suppress("DEPRECATION")
                result.success(mapOf("version" to info.versionName, "code" to info.versionCode))
            }
    }
}
