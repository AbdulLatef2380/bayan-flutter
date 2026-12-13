package com.bayanpro.app

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.bayanpro.app/icon"

    private val iconAliases = mapOf(
        "black" to "com.bayanpro.app.IconBlack",
        "wallet" to "com.bayanpro.app.IconWallet",
        "alu" to "com.bayanpro.app.IconAlu",
        "crown" to "com.bayanpro.app.IconCrown",
        "base" to "com.bayanpro.app.IconBase",
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "setIcon") {
                    val iconId = call.argument<String>("icon")
                    if (iconId == null || !iconAliases.containsKey(iconId)) {
                        result.error("INVALID_ICON", "Unknown icon id: $iconId", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val pm = applicationContext.packageManager
                        val selectedClass = iconAliases.getValue(iconId)
                        pm.setComponentEnabledSetting(
                            ComponentName(applicationContext, selectedClass),
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                            PackageManager.DONT_KILL_APP,
                        )
                        for ((id, className) in iconAliases) {
                            if (id == iconId) continue
                            pm.setComponentEnabledSetting(
                                ComponentName(applicationContext, className),
                                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                                PackageManager.DONT_KILL_APP,
                            )
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ICON_ERROR", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
