package com.thyron.thyron

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import android.os.Build
import com.thyron.mobile.ThyronVpnService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.thyron/vpn"
    private val vpnRequestCode = 9101
    private var pendingResult: MethodChannel.Result? = null
    private var pendingConfig: Map<String, String>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val config = mapOf(
                        "controlUrl" to (call.argument<String>("controlUrl") ?: ""),
                        "relayServer" to (call.argument<String>("relayServer") ?: ""),
                        "hostname" to (call.argument<String>("hostname") ?: Build.MODEL),
                    )
                    val permissionIntent = VpnService.prepare(this)
                    if (permissionIntent == null) {
                        startVpn(config)
                        result.success(null)
                    } else {
                        pendingConfig = config
                        pendingResult = result
                        startActivityForResult(permissionIntent, vpnRequestCode)
                    }
                }
                "stop" -> {
                    startService(Intent(this, ThyronVpnService::class.java).setAction(ThyronVpnService.ACTION_STOP))
                    result.success(null)
                }
                "status" -> result.success(
                    mapOf(
                        "state" to ThyronVpnService.currentState,
                        "virtualIp" to ThyronVpnService.currentVirtualIp,
                        "hostname" to ThyronVpnService.currentHostname,
                    )
                )
                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != vpnRequestCode) return
        val result = pendingResult ?: return
        if (resultCode == Activity.RESULT_OK) {
            startVpn(pendingConfig.orEmpty())
            result.success(null)
        } else {
            result.error("vpn_permission_denied", "VPN permission was denied", null)
        }
        pendingResult = null
        pendingConfig = null
    }

    private fun startVpn(config: Map<String, String>) {
        val intent = Intent(this, ThyronVpnService::class.java).apply {
            action = ThyronVpnService.ACTION_START
            putExtra(ThyronVpnService.EXTRA_CONTROL_URL, config["controlUrl"])
            putExtra(ThyronVpnService.EXTRA_RELAY_SERVER, config["relayServer"])
            putExtra(ThyronVpnService.EXTRA_HOSTNAME, config["hostname"])
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(intent) else startService(intent)
    }
}
