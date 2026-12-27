package io.maido.bassdrive

import android.content.ComponentName
import android.content.pm.PackageManager
import android.os.Build
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var iconChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        iconChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "io.maido.bassdrive/appIcon").also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method != "setIcon") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    setLauncherIcon(call.arguments == "shortwave")
                    result.success(true)
                } catch (error: RuntimeException) {
                    result.error("icon", error.message, null)
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        iconChannel?.setMethodCallHandler(null)
        iconChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    // Only switch aliases. The activity used by playback notifications stays enabled.
    private fun setLauncherIcon(shortwave: Boolean) {
        val jacketIcon = ComponentName(this, "$packageName.JacketIcon")
        val shortwaveIcon = ComponentName(this, "$packageName.ShortwaveIcon")
        val enable = if (shortwave) shortwaveIcon else jacketIcon
        val disable = if (shortwave) jacketIcon else shortwaveIcon
        fun enabled(alias: ComponentName) = when (packageManager.getComponentEnabledSetting(alias)) {
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> alias == jacketIcon
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            else -> false
        }
        if (enabled(enable) && !enabled(disable)) return

        val flags = PackageManager.DONT_KILL_APP
        val on = PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        val off = PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.setComponentEnabledSettings(listOf(
                PackageManager.ComponentEnabledSetting(enable, on, flags),
                PackageManager.ComponentEnabledSetting(disable, off, flags)
            ))
        } else {
            // Keep at least one entry point even if a launcher update fails.
            packageManager.setComponentEnabledSetting(enable, on, flags)
            packageManager.setComponentEnabledSetting(disable, off, flags)
        }
    }
}
