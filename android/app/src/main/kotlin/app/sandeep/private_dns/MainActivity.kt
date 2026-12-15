package app.sandeep.private_dns

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingVpnResult: MethodChannel.Result? = null
    private var pendingUpstream: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.sandeep.private_dns/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openPrivateDnsSettings" -> {
                        result.success(openPrivateDnsSettings())
                    }
                    "startIpDnsVpn" -> {
                        val address = call.argument<String>("address")
                        if (address.isNullOrBlank()) {
                            result.error("INVALID_DNS", "Enter a valid IPv4 or IPv6 DNS server address.", null)
                        } else {
                            val permission = VpnService.prepare(this)
                            if (permission != null) {
                                pendingVpnResult = result
                                pendingUpstream = address
                                startActivityForResult(permission, VPN_REQUEST)
                            } else {
                                startDnsVpn(address)
                                result.success(true)
                            }
                        }
                    }
                    "stopIpDnsVpn" -> {
                        val intent = Intent(this, DnsVpnService::class.java).setAction(DnsVpnService.ACTION_STOP)
                        startService(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openPrivateDnsSettings(): Boolean {
        // This action targets Android's Private DNS page rather than the Settings home screen.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val privateDnsIntent = Intent("android.settings.PRIVATE_DNS_SETTINGS")
            if (privateDnsIntent.resolveActivity(packageManager) != null) {
                return try {
                    startActivity(privateDnsIntent)
                    true
                } catch (_: Exception) {
                    openNetworkSettingsFallback()
                }
            }
        }
        return openNetworkSettingsFallback()
    }

    private fun openNetworkSettingsFallback(): Boolean {
        // Some OEM builds (including some TV/MIUI builds) do not expose the Private DNS deep link.
        // Fall back to Wi-Fi/network settings only; never send the user to the generic Settings home.
        val candidates = listOf(
            Intent(Settings.ACTION_WIFI_SETTINGS),
            Intent(Settings.ACTION_WIRELESS_SETTINGS)
        )
        for (intent in candidates) {
            if (intent.resolveActivity(packageManager) != null) {
                return try {
                    startActivity(intent)
                    true
                } catch (_: Exception) {
                    false
                }
            }
        }
        return false
    }

    @Deprecated("Deprecated by Android; retained for broad API compatibility with VpnService consent.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != VPN_REQUEST) return
        val result = pendingVpnResult
        pendingVpnResult = null
        val address = pendingUpstream
        pendingUpstream = null
        if (resultCode == Activity.RESULT_OK && !address.isNullOrBlank()) {
            startDnsVpn(address)
            result?.success(true)
        } else {
            result?.success(false)
        }
    }

    private fun startDnsVpn(address: String) {
        val intent = Intent(this, DnsVpnService::class.java)
            .setAction(DnsVpnService.ACTION_START)
            .putExtra(DnsVpnService.EXTRA_UPSTREAM, address)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(intent)
        else startService(intent)
    }

    companion object {
        private const val VPN_REQUEST = 4107
    }
}
