package id.irfan.xerafarm

import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.provider.MediaStore
import android.util.Base64
import java.io.ByteArrayOutputStream
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var pickResult: MethodChannel.Result? = null
    private var imageResult: MethodChannel.Result? = null
    private var cameraFile: File? = null
    private var pickMaxSide: Int = 512
    private var cameraPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setupPrinterChannel(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.irfan.xerafarm/notifications")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "requestPermission" -> {
                            if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                                    android.content.pm.PackageManager.PERMISSION_GRANTED
                            ) {
                                requestPermissions(
                                    arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 1401
                                )
                                result.success(false)
                            } else {
                                XeraNotifications.ensureChannel(this)
                                result.success(true)
                            }
                        }
                        "scheduleAll" -> {
                            @Suppress("UNCHECKED_CAST")
                            val items = (call.argument<List<Map<String, Any?>>>("items")
                                ?: emptyList())
                            XeraNotifications.scheduleAll(this, items)
                            result.success(items.size)
                        }
                        "showNow" -> {
                            XeraNotifications.show(
                                this,
                                (System.currentTimeMillis() % 100000).toInt(),
                                call.argument<String>("title") ?: "XeraFarm",
                                call.argument<String>("body") ?: ""
                            )
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("notif_error", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.irfan.xerafarm/files")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "saveToDownloads" -> {
                            val name = call.argument<String>("name") ?: "xerafarm-berkas"
                            val mime = call.argument<String>("mime") ?: "application/octet-stream"
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            result.success(saveToDownloads(name, mime, bytes))
                        }
                        "shareFile" -> {
                            val name = call.argument<String>("name") ?: "xerafarm-berkas"
                            val mime = call.argument<String>("mime") ?: "application/octet-stream"
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            shareFile(name, mime, bytes)
                            result.success(name)
                        }
                        "pickTextFile" -> {
                            if (pickResult != null) {
                                result.error("busy", "Pemilih berkas sedang terbuka", null)
                            } else {
                                pickResult = result
                                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "*/*"
                                    putExtra(
                                        Intent.EXTRA_MIME_TYPES,
                                        arrayOf("application/json", "text/plain", "text/*")
                                    )
                                }
                                @Suppress("DEPRECATION")
                                startActivityForResult(intent, 1209)
                            }
                        }
                        "pickImage" -> {
                            pickMaxSide = call.argument<Int>("maxSide") ?: 512
                            if (imageResult != null) {
                                result.error("busy", "Pemilih foto sedang terbuka", null)
                            } else {
                                imageResult = result
                                if (call.argument<String>("source") == "kamera") {
                                    val dir = File(cacheDir, "profile")
                                    if (!dir.exists()) dir.mkdirs()
                                    val file = File(dir, "foto-profil-${System.currentTimeMillis()}.jpg")
                                    cameraFile = file
                                    val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                                    val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                                        putExtra(MediaStore.EXTRA_OUTPUT, uri)
                                        addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    }
                                    @Suppress("DEPRECATION")
                                    startActivityForResult(intent, 1211)
                                } else if (Build.VERSION.SDK_INT >= 33) {
                                    val intent = Intent(MediaStore.ACTION_PICK_IMAGES).apply { type = "image/*" }
                                    @Suppress("DEPRECATION")
                                    startActivityForResult(intent, 1210)
                                } else {
                                    val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                                        type = "image/*"
                                        addCategory(Intent.CATEGORY_OPENABLE)
                                    }
                                    @Suppress("DEPRECATION")
                                    startActivityForResult(intent, 1210)
                                }
                            }
                        }
                        "cameraPermissionStatus" -> {
                            result.success(
                                checkSelfPermission(android.Manifest.permission.CAMERA) ==
                                    android.content.pm.PackageManager.PERMISSION_GRANTED
                            )
                        }
                        "requestCameraPermission" -> {
                            if (checkSelfPermission(android.Manifest.permission.CAMERA) ==
                                android.content.pm.PackageManager.PERMISSION_GRANTED
                            ) {
                                result.success(true)
                            } else if (cameraPermissionResult != null) {
                                result.error("busy", "Permintaan izin kamera sedang tampil", null)
                            } else {
                                cameraPermissionResult = result
                                requestPermissions(
                                    arrayOf(android.Manifest.permission.CAMERA), 1402
                                )
                            }
                        }
                        "openAppSettings" -> {
                            val intent = Intent(
                                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                            result.success(true)
                        }
                        "deviceInfo" -> {
                            val pkg = try {
                                packageManager.getPackageInfo(packageName, 0)
                            } catch (_: Exception) { null }
                            @Suppress("DEPRECATION")
                            val code = if (Build.VERSION.SDK_INT >= 28)
                                pkg?.longVersionCode else pkg?.versionCode?.toLong()
                            result.success(mapOf(
                                "model" to (Build.MODEL ?: ""),
                                "manufacturer" to (Build.MANUFACTURER ?: ""),
                                "osName" to "Android",
                                "osVersion" to (Build.VERSION.RELEASE ?: ""),
                                "osDetail" to "SDK ${Build.VERSION.SDK_INT}",
                                "appVersion" to "${pkg?.versionName ?: ""}+${code ?: ""}"
                            ))
                        }
                        "openUrl" -> {
                            val url = call.argument<String>("url") ?: ""
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                            startActivity(intent)
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("file_error", e.message, null)
                }
            }
    }

    private fun saveToDownloads(name: String, mime: String, bytes: ByteArray): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, name)
                put(MediaStore.Downloads.MIME_TYPE, mime)
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            }
            val uri: Uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Tidak bisa membuat berkas di Unduhan")
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("Tidak bisa menulis berkas di Unduhan")
            return "Unduhan/$name"
        }
        val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: filesDir
        if (!dir.exists()) dir.mkdirs()
        val file = File(dir, name)
        file.writeBytes(bytes)
        return file.absolutePath
    }

    private fun shareFile(name: String, mime: String, bytes: ByteArray) {
        val dir = File(cacheDir, "exports")
        if (!dir.exists()) dir.mkdirs()
        val file = File(dir, name)
        file.writeBytes(bytes)
        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = mime
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, name)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(Intent.createChooser(intent, "Bagikan $name"))
    }

    private fun encodeProfileImage(uri: Uri?, file: File?): String {
        val bytes: ByteArray = when {
            file != null -> file.readBytes()
            uri != null -> contentResolver.openInputStream(uri)?.use { it.readBytes() }
                ?: throw IllegalStateException("Foto tidak bisa dibaca")
            else -> throw IllegalStateException("Foto tidak ditemukan")
        }
        var bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            ?: throw IllegalStateException("Berkas bukan gambar yang valid")
        try {
            val exif = ExifInterface(bytes.inputStream())
            val orientation = exif.getAttributeInt(
                ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
            val matrix = Matrix()
            when (orientation) {
                ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
                ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
                ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            }
            if (!matrix.isIdentity) {
                bitmap = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
            }
        } catch (_: Exception) {
        }
        val maxSide = pickMaxSide.coerceIn(128, 2048)
        if (bitmap.width > maxSide || bitmap.height > maxSide) {
            val scale = maxSide.toFloat() / maxOf(bitmap.width, bitmap.height)
            bitmap = Bitmap.createScaledBitmap(
                bitmap,
                (bitmap.width * scale).toInt().coerceAtLeast(1),
                (bitmap.height * scale).toInt().coerceAtLeast(1),
                true
            )
        }
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, 85, out)
        return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 1402) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == android.content.pm.PackageManager.PERMISSION_GRANTED
            cameraPermissionResult?.success(granted)
            cameraPermissionResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 1210 || requestCode == 1211) {
            val result = imageResult
            imageResult = null
            if (result == null) return
            if (resultCode != RESULT_OK) {
                result.success(null)
                return
            }
            try {
                result.success(
                    if (requestCode == 1211) encodeProfileImage(null, cameraFile)
                    else encodeProfileImage(data?.data, null)
                )
            } catch (e: Exception) {
                result.error("image_error", e.message, null)
            }
            return
        }
        if (requestCode != 1209) return
        val result = pickResult
        pickResult = null
        if (result == null) return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            val text = contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
            if (text == null) {
                result.error("read_error", "Berkas tidak bisa dibaca", null)
            } else {
                result.success(text)
            }
        } catch (e: Exception) {
            result.error("read_error", e.message, null)
        }
    }
    // ---------- Printer Bluetooth / USB ESC/POS ----------
    private var btSocket: android.bluetooth.BluetoothSocket? = null
    private var btName: String? = null
    private var usbConnection: android.hardware.usb.UsbDeviceConnection? = null
    private var usbInterface: android.hardware.usb.UsbInterface? = null
    private var usbEndpoint: android.hardware.usb.UsbEndpoint? = null
    private var usbName: String? = null
    private var usbPermissionResult: MethodChannel.Result? = null
    private var usbPendingDevice: android.hardware.usb.UsbDevice? = null

    private fun btAdapter(): android.bluetooth.BluetoothAdapter? {
        val mgr = getSystemService(android.bluetooth.BluetoothManager::class.java)
        return mgr?.adapter
    }

    private fun ensureBluetoothPermissions(): Boolean {
        if (Build.VERSION.SDK_INT < 31) return true
        val perms = arrayOf(
            android.Manifest.permission.BLUETOOTH_SCAN,
            android.Manifest.permission.BLUETOOTH_CONNECT
        )
        val missing = perms.filter {
            checkSelfPermission(it) != android.content.pm.PackageManager.PERMISSION_GRANTED
        }
        if (missing.isNotEmpty()) {
            requestPermissions(missing.toTypedArray(), 1301)
            return false
        }
        return true
    }

    private fun deviceMap(d: android.bluetooth.BluetoothDevice): Map<String, Any?> {
        val name = try { d.name } catch (_: SecurityException) { null }
        return mapOf(
            "name" to (name ?: "Perangkat Bluetooth"),
            "address" to d.address,
            "bonded" to (d.bondState == android.bluetooth.BluetoothDevice.BOND_BONDED)
        )
    }

    private fun scanBluetooth(result: MethodChannel.Result) {
        if (!ensureBluetoothPermissions()) {
            result.error("permission", "Izinkan Bluetooth, lalu scan lagi.", null); return
        }
        val adapter = btAdapter()
        if (adapter == null) { result.error("no_bluetooth", "HP ini tidak punya Bluetooth.", null); return }
        if (!adapter.isEnabled) { result.error("bluetooth_off", "Bluetooth mati. Nyalakan dulu.", null); return }
        val found = linkedMapOf<String, Map<String, Any?>>()
        try {
            adapter.bondedDevices?.forEach { found[it.address] = deviceMap(it) }
        } catch (_: SecurityException) {}
        var done = false
        val receiver = object : android.content.BroadcastReceiver() {
            override fun onReceive(ctx: android.content.Context, intent: android.content.Intent) {
                if (intent.action == android.bluetooth.BluetoothDevice.ACTION_FOUND) {
                    val d: android.bluetooth.BluetoothDevice? =
                        if (Build.VERSION.SDK_INT >= 33)
                            intent.getParcelableExtra(android.bluetooth.BluetoothDevice.EXTRA_DEVICE, android.bluetooth.BluetoothDevice::class.java)
                        else @Suppress("DEPRECATION") intent.getParcelableExtra(android.bluetooth.BluetoothDevice.EXTRA_DEVICE)
                    if (d != null) found[d.address] = deviceMap(d)
                }
            }
        }
        registerReceiver(receiver, android.content.IntentFilter(android.bluetooth.BluetoothDevice.ACTION_FOUND))
        try { adapter.cancelDiscovery(); adapter.startDiscovery() } catch (_: SecurityException) {}
        android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
            if (done) return@postDelayed
            done = true
            try { adapter.cancelDiscovery() } catch (_: SecurityException) {}
            try { unregisterReceiver(receiver) } catch (_: Exception) {}
            result.success(found.values.toList())
        }, 6000)
    }

    private fun connectBluetooth(address: String, result: MethodChannel.Result) {
        if (!ensureBluetoothPermissions()) {
            result.error("permission", "Izinkan Bluetooth, lalu connect lagi.", null); return
        }
        Thread {
            try {
                val adapter = btAdapter() ?: throw IllegalStateException("Bluetooth tidak tersedia")
                val device = adapter.getRemoteDevice(address)
                try { adapter.cancelDiscovery() } catch (_: SecurityException) {}
                btSocket?.close()
                val uuid = java.util.UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
                var socket: android.bluetooth.BluetoothSocket? = null
                try {
                    socket = device.createRfcommSocketToServiceRecord(uuid)
                    socket.connect()
                } catch (e: Exception) {
                    try { socket?.close() } catch (_: Exception) {}
                    // Fallback channel 1, umum di printer thermal murah.
                    val m = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                    socket = m.invoke(device, 1) as android.bluetooth.BluetoothSocket
                    socket.connect()
                }
                btSocket = socket
                btName = try { device.name } catch (_: SecurityException) { null } ?: address
                runOnUiThread { result.success("Printer Bluetooth terhubung: $btName") }
            } catch (e: Exception) {
                btSocket = null; btName = null
                runOnUiThread { result.error("bt_connect", "Gagal connect Bluetooth: ${e.message}", null) }
            }
        }.start()
    }

    private fun usbManager() = getSystemService(android.hardware.usb.UsbManager::class.java)

    private fun listUsb(): List<Map<String, Any?>> {
        val mgr = usbManager() ?: return emptyList()
        return mgr.deviceList.values.map { d ->
            mapOf(
                "deviceId" to d.deviceId,
                "name" to (d.productName ?: d.deviceName ?: "Printer USB"),
                "vendorId" to d.vendorId,
                "productId" to d.productId,
                "hasPermission" to mgr.hasPermission(d)
            )
        }
    }

    private fun openUsb(device: android.hardware.usb.UsbDevice): String {
        val mgr = usbManager() ?: throw IllegalStateException("USB tidak tersedia")
        var iface: android.hardware.usb.UsbInterface? = null
        var endpoint: android.hardware.usb.UsbEndpoint? = null
        for (i in 0 until device.interfaceCount) {
            val cand = device.getInterface(i)
            for (j in 0 until cand.endpointCount) {
                val ep = cand.getEndpoint(j)
                if (ep.type == android.hardware.usb.UsbConstants.USB_ENDPOINT_XFER_BULK &&
                    ep.direction == android.hardware.usb.UsbConstants.USB_DIR_OUT) {
                    iface = cand; endpoint = ep; break
                }
            }
            if (endpoint != null) break
        }
        if (iface == null || endpoint == null)
            throw IllegalStateException("Endpoint bulk OUT printer tidak ditemukan")
        val conn = mgr.openDevice(device)
            ?: throw IllegalStateException("Tidak bisa membuka printer USB. Cek kabel OTG dan izin.")
        if (!conn.claimInterface(iface, true)) {
            conn.close(); throw IllegalStateException("Interface USB tidak bisa diklaim")
        }
        disconnectUsbInternal()
        usbConnection = conn; usbInterface = iface; usbEndpoint = endpoint
        usbName = device.productName ?: device.deviceName
        return "Printer USB terhubung: $usbName"
    }

    private fun disconnectUsbInternal() {
        try { usbInterface?.let { usbConnection?.releaseInterface(it) } } catch (_: Exception) {}
        try { usbConnection?.close() } catch (_: Exception) {}
        usbConnection = null; usbInterface = null; usbEndpoint = null; usbName = null
    }

    private fun connectUsb(deviceId: Int, result: MethodChannel.Result) {
        val mgr = usbManager()
        if (mgr == null) { result.error("no_usb", "USB tidak tersedia.", null); return }
        val device = mgr.deviceList.values.firstOrNull { it.deviceId == deviceId }
        if (device == null) { result.error("usb_not_found", "Printer USB tidak ditemukan. Colok OTG lalu scan lagi.", null); return }
        if (mgr.hasPermission(device)) {
            try { result.success(openUsb(device)) }
            catch (e: Exception) { result.error("usb_connect", e.message, null) }
            return
        }
        if (usbPermissionResult != null) {
            result.error("busy", "Permintaan izin USB sedang tampil.", null); return
        }
        usbPermissionResult = result
        usbPendingDevice = device
        val action = "$packageName.USB_PERMISSION"
        val receiver = object : android.content.BroadcastReceiver() {
            override fun onReceive(ctx: android.content.Context, intent: android.content.Intent) {
                if (intent.action != action) return
                try { unregisterReceiver(this) } catch (_: Exception) {}
                val r = usbPermissionResult; val dev = usbPendingDevice
                usbPermissionResult = null; usbPendingDevice = null
                val granted = intent.getBooleanExtra(android.hardware.usb.UsbManager.EXTRA_PERMISSION_GRANTED, false)
                if (!granted || dev == null) {
                    r?.error("usb_permission", "Izin USB ditolak.", null); return
                }
                try { r?.success(openUsb(dev)) }
                catch (e: Exception) { r?.error("usb_connect", e.message, null) }
            }
        }
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(receiver, android.content.IntentFilter(action), RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(receiver, android.content.IntentFilter(action))
        }
        val flags = if (Build.VERSION.SDK_INT >= 31) android.app.PendingIntent.FLAG_MUTABLE else 0
        val pi = android.app.PendingIntent.getBroadcast(
            this, 0, android.content.Intent(action).setPackage(packageName), flags
        )
        mgr.requestPermission(device, pi)
    }

    private fun setupPrinterChannel(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "id.irfan.xerafarm/printer")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "status" -> result.success(mapOf(
                            "bluetoothConnected" to (btSocket?.isConnected == true),
                            "bluetoothName" to btName,
                            "usbConnected" to (usbConnection != null),
                            "usbName" to usbName
                        ))
                        "scanBluetooth" -> scanBluetooth(result)
                        "pairBluetooth" -> {
                            if (!ensureBluetoothPermissions()) {
                                result.error("permission", "Izinkan Bluetooth, lalu pair lagi.", null)
                            } else {
                                val address = call.argument<String>("address") ?: ""
                                val device = btAdapter()?.getRemoteDevice(address)
                                if (device == null) result.error("not_found", "Perangkat tidak ditemukan.", null)
                                else if (device.bondState == android.bluetooth.BluetoothDevice.BOND_BONDED)
                                    result.success("Sudah pair. Tinggal Connect.")
                                else {
                                    device.createBond()
                                    result.success("Pairing dimulai. Setujui dialog Bluetooth, lalu scan lagi dan Connect.")
                                }
                            }
                        }
                        "connectBluetooth" -> connectBluetooth(call.argument<String>("address") ?: "", result)
                        "disconnectBluetooth" -> {
                            try { btSocket?.close() } catch (_: Exception) {}
                            btSocket = null; btName = null
                            result.success("Bluetooth diputuskan.")
                        }
                        "printBluetooth" -> {
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            val socket = btSocket
                            if (socket == null || !socket.isConnected) {
                                result.error("not_connected", "Printer Bluetooth belum terhubung.", null)
                            } else Thread {
                                try {
                                    socket.outputStream.write(bytes)
                                    socket.outputStream.flush()
                                    runOnUiThread { result.success("Struk terkirim ke printer Bluetooth.") }
                                } catch (e: Exception) {
                                    runOnUiThread { result.error("bt_print", "Gagal cetak Bluetooth: ${e.message}", null) }
                                }
                            }.start()
                        }
                        "listUsb" -> result.success(listUsb())
                        "connectUsb" -> connectUsb(call.argument<Int>("deviceId") ?: -1, result)
                        "disconnectUsb" -> { disconnectUsbInternal(); result.success("USB diputuskan.") }
                        "printUsb" -> {
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            val conn = usbConnection; val ep = usbEndpoint
                            if (conn == null || ep == null) {
                                result.error("not_connected", "Printer USB belum terhubung.", null)
                            } else Thread {
                                try {
                                    var offset = 0
                                    while (offset < bytes.size) {
                                        val chunk = minOf(1024, bytes.size - offset)
                                        val sent = conn.bulkTransfer(ep, bytes, offset, chunk, 5000)
                                        if (sent <= 0) throw IllegalStateException("bulkTransfer gagal")
                                        offset += sent
                                    }
                                    runOnUiThread { result.success("Struk terkirim ke printer USB.") }
                                } catch (e: Exception) {
                                    runOnUiThread { result.error("usb_print", "Gagal cetak USB: ${e.message}", null) }
                                }
                            }.start()
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("printer_error", e.message, null)
                }
            }
    }

}
