package com.tantalum.mobile

import android.Manifest
import android.bluetooth.BluetoothDevice
import android.bluetooth.le.ScanResult
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiNetworkSpecifier
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.espressif.provisioning.DeviceConnectionEvent
import com.espressif.provisioning.ESPConstants
import com.espressif.provisioning.ESPDevice
import com.espressif.provisioning.ESPProvisionManager
import com.espressif.provisioning.WiFiAccessPoint
import com.espressif.provisioning.listeners.BleScanListener
import com.espressif.provisioning.listeners.ProvisionListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.greenrobot.eventbus.EventBus
import org.greenrobot.eventbus.Subscribe
import org.greenrobot.eventbus.ThreadMode

class MainActivity : FlutterActivity() {
    private val channelName = "com.tantalum.mobile/provisioning"
    private val permissionRequestCode = 4102
    private val mainHandler = Handler(Looper.getMainLooper())
    private var permissionContinuation: (() -> Unit)? = null
    private var permissionResult: MethodChannel.Result? = null
    private var provisioningSession: ProvisioningSession? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "scanBle" -> scanBle(call, result)
                "provisionBle" -> provisionBle(call, result)
                "provisionSoftAp" -> provisionSoftAp(call, result)
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        provisioningSession?.finishWithCancellation()
        provisioningSession = null
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequestCode) {
            return
        }

        val continuation = permissionContinuation
        val result = permissionResult
        permissionContinuation = null
        permissionResult = null

        if (grantResults.all { it == PackageManager.PERMISSION_GRANTED }) {
            continuation?.invoke()
            return
        }

        result?.error(
            "permission-denied",
            "Bluetooth, nearby-device, location, and WiFi permissions are required for board provisioning.",
            null,
        )
    }

    private fun scanBle(call: MethodCall, result: MethodChannel.Result) {
        val prefix = call.argument<String>("prefix")?.trim().takeUnless { it.isNullOrEmpty() } ?: "Tantalum-"
        withRuntimePermissions(blePermissions(), result) {
            val manager = ESPProvisionManager.getInstance(applicationContext)
            val foundNames = linkedSetOf<String>()
            var completed = false

            fun complete() {
                if (completed) return
                completed = true
                try {
                    manager.stopBleScan()
                } catch (_: Exception) {
                }
                result.success(foundNames.toList())
            }

            mainHandler.postDelayed({ complete() }, 8000)
            manager.searchBleEspDevices(prefix, object : BleScanListener {
                override fun scanStartFailed() {
                    if (!completed) {
                        completed = true
                        result.error("ble-scan-unavailable", "Bluetooth scanning could not be started.", null)
                    }
                }

                override fun onPeripheralFound(device: BluetoothDevice?, scanResult: ScanResult?) {
                    val name = bluetoothDeviceName(device, scanResult)
                    if (!name.isNullOrBlank()) {
                        foundNames.add(name)
                    }
                }

                override fun scanCompleted() {
                    complete()
                }

                override fun onFailure(e: Exception?) {
                    if (!completed) {
                        completed = true
                        result.error("ble-scan-failed", e?.message ?: "BLE scan failed.", null)
                    }
                }
            })
        }
    }

    private fun provisionBle(call: MethodCall, result: MethodChannel.Result) {
        val request = ProvisionRequest.from(call)
        if (request == null) {
            result.error("invalid-request", "serviceName, ssid, and password are required.", null)
            return
        }

        withRuntimePermissions(blePermissions(), result) {
            startProvisioningSession(result) {
                startBleProvisioning(request, result)
            }
        }
    }

    private fun provisionSoftAp(call: MethodCall, result: MethodChannel.Result) {
        val request = ProvisionRequest.from(call)
        if (request == null) {
            result.error("invalid-request", "serviceName, ssid, and password are required.", null)
            return
        }

        withRuntimePermissions(softApPermissions(), result) {
            startProvisioningSession(result) {
                startSoftApProvisioning(request, result)
            }
        }
    }

    private fun startProvisioningSession(result: MethodChannel.Result, start: () -> Unit) {
        if (provisioningSession != null) {
            result.error("provisioning-busy", "Another provisioning request is already running.", null)
            return
        }
        start()
    }

    private fun startBleProvisioning(request: ProvisionRequest, result: MethodChannel.Result) {
        val manager = ESPProvisionManager.getInstance(applicationContext)
        val device = manager.createESPDevice(
            ESPConstants.TransportType.TRANSPORT_BLE,
            ESPConstants.SecurityType.SECURITY_1,
        )
        device.proofOfPossession = request.pop
        val session = ProvisioningSession(result, device, request)
        provisioningSession = session
        session.startTimeout()
        EventBus.getDefault().register(session)

        manager.searchBleEspDevices(request.serviceName, object : BleScanListener {
            override fun scanStartFailed() {
                session.fail("ble-scan-unavailable", "Bluetooth scanning could not be started.")
            }

            override fun onPeripheralFound(btDevice: BluetoothDevice?, scanResult: ScanResult?) {
                if (btDevice == null || session.connectingOrFinished) {
                    return
                }

                val name = bluetoothDeviceName(btDevice, scanResult)
                if (name != request.serviceName) {
                    return
                }

                val serviceUuid = scanResult?.scanRecord?.serviceUuids?.firstOrNull()?.uuid?.toString()
                if (serviceUuid.isNullOrBlank()) {
                    session.fail("ble-service-missing", "The board did not advertise an Espressif provisioning service UUID.")
                    return
                }

                session.connectingOrFinished = true
                try {
                    manager.stopBleScan()
                } catch (_: Exception) {
                }
                device.connectBLEDevice(btDevice, serviceUuid)
            }

            override fun scanCompleted() {
                if (!session.connectingOrFinished) {
                    session.fail("ble-device-not-found", "No Tantalum board named ${request.serviceName} was found over BLE.")
                }
            }

            override fun onFailure(e: Exception?) {
                session.fail("ble-scan-failed", e?.message ?: "BLE scan failed.")
            }
        })
    }

    private fun startSoftApProvisioning(request: ProvisionRequest, result: MethodChannel.Result) {
        val device = ESPProvisionManager.getInstance(applicationContext).createESPDevice(
            ESPConstants.TransportType.TRANSPORT_SOFTAP,
            ESPConstants.SecurityType.SECURITY_1,
        )
        device.proofOfPossession = request.pop
        val ap = WiFiAccessPoint()
        ap.wifiName = request.serviceName
        ap.password = request.serviceKey
        device.setWifiDevice(ap)

        val session = ProvisioningSession(result, device, request)
        provisioningSession = session
        session.startTimeout()
        EventBus.getDefault().register(session)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            connectToOpenSoftAp(request.serviceName, session) {
                device.connectWiFiDevice()
            }
        } else {
            device.connectToDevice()
        }
    }

    private fun connectToOpenSoftAp(serviceName: String, session: ProvisioningSession, onConnected: () -> Unit) {
        val connectivityManager = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val specifier = WifiNetworkSpecifier.Builder()
            .setSsid(serviceName)
            .build()
        val request = NetworkRequest.Builder()
            .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
            .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .setNetworkSpecifier(specifier)
            .build()
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                connectivityManager.bindProcessToNetwork(network)
                session.networkCallback = this
                session.connectivityManager = connectivityManager
                mainHandler.post { onConnected() }
            }

            override fun onUnavailable() {
                session.fail("softap-unavailable", "Android could not connect to ${serviceName}.")
            }

            override fun onLost(network: Network) {
                if (!session.finished) {
                    session.fail("softap-lost", "The SoftAP connection was lost.")
                }
            }
        }

        session.networkCallback = callback
        session.connectivityManager = connectivityManager
        connectivityManager.requestNetwork(request, callback)
    }

    private fun bluetoothDeviceName(device: BluetoothDevice?, scanResult: ScanResult?): String? {
        val scanName = scanResult?.scanRecord?.deviceName
        if (!scanName.isNullOrBlank()) {
            return scanName
        }
        return try {
            device?.name
        } catch (_: SecurityException) {
            null
        }
    }

    private fun blePermissions(): Array<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.ACCESS_FINE_LOCATION,
            )
        } else {
            arrayOf(
                Manifest.permission.BLUETOOTH,
                Manifest.permission.BLUETOOTH_ADMIN,
                Manifest.permission.ACCESS_FINE_LOCATION,
            )
        }
    }

    private fun softApPermissions(): Array<String> {
        val permissions = mutableListOf(
            Manifest.permission.ACCESS_FINE_LOCATION,
            Manifest.permission.ACCESS_WIFI_STATE,
            Manifest.permission.CHANGE_WIFI_STATE,
            Manifest.permission.ACCESS_NETWORK_STATE,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            permissions.add(Manifest.permission.BLUETOOTH_CONNECT)
        }
        return permissions.toTypedArray()
    }

    private fun withRuntimePermissions(
        permissions: Array<String>,
        result: MethodChannel.Result,
        continuation: () -> Unit,
    ) {
        val missing = permissions
            .filter { ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED }
            .toTypedArray()
        if (missing.isEmpty()) {
            continuation()
            return
        }

        if (permissionContinuation != null) {
            result.error("permission-request-active", "Another Android permission request is already active.", null)
            return
        }

        permissionContinuation = continuation
        permissionResult = result
        ActivityCompat.requestPermissions(this, missing, permissionRequestCode)
    }

    private data class ProvisionRequest(
        val serviceName: String,
        val pop: String,
        val ssid: String,
        val password: String,
        val serviceKey: String,
    ) {
        companion object {
            fun from(call: MethodCall): ProvisionRequest? {
                val serviceName = call.argument<String>("serviceName")?.trim().orEmpty()
                val ssid = call.argument<String>("ssid")?.trim().orEmpty()
                val password = call.argument<String>("password") ?: return null
                if (serviceName.isBlank() || ssid.isBlank()) {
                    return null
                }
                return ProvisionRequest(
                    serviceName = serviceName,
                    pop = call.argument<String>("pop") ?: "",
                    ssid = ssid,
                    password = password,
                    serviceKey = call.argument<String>("serviceKey") ?: "",
                )
            }
        }
    }

    private inner class ProvisioningSession(
        private val result: MethodChannel.Result,
        private val device: ESPDevice,
        private val request: ProvisionRequest,
    ) {
        var connectingOrFinished = false
        var finished = false
        var connectivityManager: ConnectivityManager? = null
        var networkCallback: ConnectivityManager.NetworkCallback? = null
        private val timeout = Runnable {
            fail("provisioning-timeout", "The board did not finish provisioning before the timeout.")
        }

        fun startTimeout() {
            mainHandler.postDelayed(timeout, 150000)
        }

        fun finishWithCancellation() {
            fail("provisioning-cancelled", "Provisioning was cancelled.")
        }

        @Subscribe(threadMode = ThreadMode.MAIN)
        fun onDeviceConnectionEvent(event: DeviceConnectionEvent) {
            if (finished) return
            when (event.eventType) {
                ESPConstants.EVENT_DEVICE_CONNECTED -> {
                    connectingOrFinished = true
                    device.provision(request.ssid, request.password, listener)
                }
                ESPConstants.EVENT_DEVICE_CONNECTION_FAILED -> fail("device-connect-failed", "Could not connect to ${request.serviceName}.")
                ESPConstants.EVENT_DEVICE_DISCONNECTED -> {
                    if (!finished) {
                        fail("device-disconnected", "The board disconnected during provisioning.")
                    }
                }
            }
        }

        private val listener = object : ProvisionListener {
            override fun createSessionFailed(e: Exception?) {
                fail("session-failed", e?.message ?: "Could not establish a secure provisioning session.")
            }

            override fun wifiConfigSent() {
            }

            override fun wifiConfigFailed(e: Exception?) {
                fail("wifi-config-failed", e?.message ?: "Could not send WiFi credentials to the board.")
            }

            override fun wifiConfigApplied() {
            }

            override fun wifiConfigApplyFailed(e: Exception?) {
                fail("wifi-apply-failed", e?.message ?: "The board could not apply the WiFi credentials.")
            }

            override fun provisioningFailedFromDevice(reason: ESPConstants.ProvisionFailureReason?) {
                fail("device-provisioning-failed", "The board rejected provisioning: ${reason ?: ESPConstants.ProvisionFailureReason.UNKNOWN}.")
            }

            override fun deviceProvisioningSuccess() {
                succeed()
            }

            override fun onProvisioningFailed(e: Exception?) {
                fail("provisioning-failed", e?.message ?: "Provisioning failed.")
            }
        }

        fun succeed() {
            if (finished) return
            finished = true
            cleanup()
            result.success(null)
        }

        fun fail(code: String, message: String) {
            if (finished) return
            finished = true
            cleanup()
            result.error(code, message, null)
        }

        private fun cleanup() {
            mainHandler.removeCallbacks(timeout)
            try {
                ESPProvisionManager.getInstance(applicationContext).stopBleScan()
            } catch (_: Exception) {
            }
            try {
                EventBus.getDefault().unregister(this)
            } catch (_: Exception) {
            }
            try {
                device.disconnectDevice()
            } catch (_: Exception) {
            }
            try {
                val manager = connectivityManager
                val callback = networkCallback
                if (manager != null && callback != null) {
                    manager.unregisterNetworkCallback(callback)
                }
                manager?.bindProcessToNetwork(null)
            } catch (_: Exception) {
            }
            if (provisioningSession === this) {
                provisioningSession = null
            }
        }
    }
}
