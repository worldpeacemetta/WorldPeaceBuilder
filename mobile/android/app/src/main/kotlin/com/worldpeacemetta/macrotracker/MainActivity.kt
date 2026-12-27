package com.worldpeacemetta.macrotracker

import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.content.Context
import android.os.Build
import android.os.CancellationSignal
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var biometricRequest: CancellationSignal? = null

    override fun onDestroy() {
        biometricRequest?.cancel()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
