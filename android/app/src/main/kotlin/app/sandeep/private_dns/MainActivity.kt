package app.sandeep.private_dns
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.sandeep.private_dns/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openPrivateDnsSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)
                                Intent(Settings.ACTION_PRIVATE_DNS_SETTINGS)
                            else Intent(Settings.ACTION_WIRELESS_SETTINGS)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            try { startActivity(Intent(Settings.ACTION_SETTINGS)); result.success(true) }
                            catch (_: Exception) { result.success(false) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
