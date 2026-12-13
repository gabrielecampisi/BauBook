package it.dogapp.dog_app

import android.app.Activity
import android.Manifest
import android.content.pm.PackageManager
import android.location.LocationManager
import android.location.LocationListener
import android.location.Location
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import java.io.File
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// BauBook: oltre a Flutter, espone un piccolo canale per scrivere le copie
/// automatiche in una cartella scelta dall'utente con lo Storage Access
/// Framework (content://). Il permesso viene chiesto in scrittura e reso
/// persistente dal picker, così il salvataggio funziona anche dopo il riavvio.
class MainActivity : FlutterFragmentActivity() {
    private var locationResult: MethodChannel.Result? = null
    private val locationRequest = 9622
    private fun finishLocation(location: Location?, error: String = "location_unavailable") {
        val result = locationResult ?: return
        locationResult = null
        if (location != null) result.success(listOf(location.latitude, location.longitude))
        else result.error(error, null, null)
    }
    @Suppress("MissingPermission", "DEPRECATION")
    private fun locate() {
        val manager = getSystemService(LOCATION_SERVICE) as LocationManager
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && !manager.isLocationEnabled) {
                finishLocation(null, "location_disabled"); return
            }
            // Con il solo permesso approssimativo sono usabili rete e passivo.
            val known = listOf(LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)
                .mapNotNull { runCatching { manager.getLastKnownLocation(it) }.getOrNull() }
                .maxByOrNull { it.time }
            if (known != null && System.currentTimeMillis() - known.time < 120000) { finishLocation(known); return }
            val provider = LocationManager.NETWORK_PROVIDER
            if (!manager.isProviderEnabled(provider)) { finishLocation(known); return }
            val pending = locationResult
            val listener = LocationListener { location -> if (locationResult === pending) finishLocation(location) }
            manager.requestSingleUpdate(provider, listener, Looper.getMainLooper())
            Handler(Looper.getMainLooper()).postDelayed({ manager.removeUpdates(listener); if (locationResult === pending) finishLocation(known) }, 20000)
        } catch (_: Exception) { finishLocation(null) }
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == locationRequest) {
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) locate() else finishLocation(null, "permission_denied")
        }
    }
    private var stickerResult: MethodChannel.Result? = null
    private val stickerRequest = 9621
    private val channelName = "it.baubook.app/saf"
    private val localBackupRequest = 9623
    private data class LocalBackupRequest(val result: MethodChannel.Result, val source: File?)
    private var localBackupResult: LocalBackupRequest? = null

    private fun pickLocalBackup(result: MethodChannel.Result, source: File?, name: String?) {
        if (localBackupResult != null) {
            result.error("backup_busy", null, null)
            return
        }
        val intent = Intent(if (source == null) Intent.ACTION_OPEN_DOCUMENT else Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            putExtra(Intent.EXTRA_LOCAL_ONLY, true)
            type = if (source == null) "*/*" else "application/json"
            if (source != null) putExtra(Intent.EXTRA_TITLE, name)
        }
        try {
            localBackupResult = LocalBackupRequest(result, source)
            startActivityForResult(intent, localBackupRequest)
        } catch (_: Exception) {
            localBackupResult = null
            result.error("backup_picker_unavailable", null, null)
        }
    }

    private fun completeLocalBackup(resultCode: Int, data: Intent?) {
        val pending = localBackupResult ?: return
        localBackupResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.result.success(null)
            return
        }
        // Stream through a private temporary file, never through a huge channel message.
        Thread {
            var temporary: File? = null
            try {
                val source = pending.source
                if (source != null) {
                    val output = contentResolver.openOutputStream(uri, "wt")
                        ?: error("Cannot open destination")
                    output.use { out -> source.inputStream().use { it.copyTo(out) } }
                    pending.result.success(true)
                } else {
                    val file = File.createTempFile("baubook_import_", ".json", cacheDir)
                    temporary = file
                    val input = contentResolver.openInputStream(uri) ?: error("Cannot open source")
                    input.use { src -> file.outputStream().use { src.copyTo(it) } }
                    pending.result.success(file.path)
                    temporary = null // Dart removes it after reading.
                }
            } catch (_: Exception) {
                temporary?.delete()
                // ACTION_CREATE_DOCUMENT only creates a new file, never overwrites an existing one.
                if (pending.source != null) runCatching { DocumentsContract.deleteDocument(contentResolver, uri) }
                pending.result.error("backup_io_error", null, null)
            }
        }.start()
    }


    private var widgetChannel: MethodChannel? = null
    private var widgetReady = false

    private fun takeWidgetAction(): Map<String, String>? {
        val action = intent?.getStringExtra("bau_widget_action") ?: return null
        val animal = intent?.getStringExtra("bau_widget_animal")
        val entry = intent?.getStringExtra("bau_widget_entry")
        intent?.removeExtra("bau_widget_action")
        intent?.removeExtra("bau_widget_animal")
        intent?.removeExtra("bau_widget_entry")
        return buildMap { put("action", action); if (animal != null) put("animal", animal); if (entry != null) put("entry", entry) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (widgetReady) takeWidgetAction()?.let { widgetChannel?.invokeMethod("openAction", it) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "it.baubook.app/widgets")
        widgetChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeAction" -> { widgetReady = true; result.success(takeWidgetAction()) }
                "publish" -> {
                    val value = call.arguments as? String
                    if (value == null || value.length > 500000) result.success(false)
                    else {
                        val saved = getSharedPreferences("baubook_widgets", MODE_PRIVATE).edit().putString("snapshot", value).commit()
                        if (saved) BauWidgetProvider.updateAll(this)
                        result.success(saved)
                    }
                }
                else -> result.notImplemented()
            }
        }
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "it.baubook.app/local_backup").setMethodCallHandler { call, result ->
            when (call.method) {
                "save" -> {
                    val path = call.argument<String>("path")
                    val name = call.argument<String>("name")
                    if (path == null || name.isNullOrBlank()) result.error("backup_invalid", null, null)
                    else pickLocalBackup(result, File(path), name)
                }
                "restore" -> pickLocalBackup(result, null, null)
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "it.baubook.app/location").setMethodCallHandler { call, result ->
            if (call.method != "current") result.notImplemented()
            else if (locationResult != null) result.error("location_busy", null, null)
            else {
                locationResult = result
                if (checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED) locate()
                else requestPermissions(arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION), locationRequest)
            }
        }
        MethodChannel(messenger, "it.baubook.app/stickers").setMethodCallHandler { call, result ->
            if (call.method != "addPack") {
                result.notImplemented()
            } else if (stickerResult != null) {
                result.success("failed")
            } else {
                val intent = Intent("com.whatsapp.intent.action.ENABLE_STICKER_PACK").apply {
                    putExtra("sticker_pack_id", "baubook_muffin_01")
                    putExtra("sticker_pack_authority", "$packageName.stickers")
                    putExtra("sticker_pack_name", "Muffin - BauBook")
                }
                val targets = listOf("com.whatsapp", "com.whatsapp.w4b").filter {
                    Intent(intent).setPackage(it).resolveActivity(packageManager) != null
                }
                if (targets.isEmpty()) {
                    result.success("unavailable")
                } else {
                    try {
                        stickerResult = result
                        val target = Intent(intent).setPackage(targets.first())
                        val launch = if (targets.size == 1) target else
                            Intent.createChooser(target, null).apply {
                                putExtra(Intent.EXTRA_INITIAL_INTENTS,
                                    arrayOf(Intent(intent).setPackage(targets[1])))
                            }
                        startActivityForResult(launch, stickerRequest)
                    } catch (e: Exception) {
                        stickerResult = null
                        result.success("failed")
                    }
                }
            }
        }
        MethodChannel(messenger, channelName, io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "write" -> {
                            val tree = Uri.parse(call.argument<String>("treeUri") ?: "")
                            val name = call.argument<String>("name") ?: ""
                            val bytes = call.argument<ByteArray>("bytes") ?: ByteArray(0)
                            val keep = call.argument<Int>("keep") ?: 7
                            write(tree, name, bytes, keep)
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("saf_error", e.message, null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == localBackupRequest) {
            completeLocalBackup(resultCode, data)
            return
        }
        if (requestCode == stickerRequest) {
            val status = when {
                resultCode == Activity.RESULT_OK -> "added"
                data?.hasExtra("validation_error") == true -> "failed"
                else -> "cancelled"
            }
            stickerResult?.success(status)
            stickerResult = null
        }
    }

    /// Nomi e id dei documenti nella cartella scelta.
    private fun children(tree: Uri): List<Pair<String, String>> {
        val parent = DocumentsContract.getTreeDocumentId(tree)
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parent)
        val found = mutableListOf<Pair<String, String>>()
        contentResolver.query(
            childrenUri,
            arrayOf(
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            ),
            null,
            null,
            null,
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                val name = cursor.getString(0) ?: continue
                val id = cursor.getString(1) ?: continue
                found.add(name to id)
            }
        }
        return found
    }

    /// Scrive la copia e cancella le più vecchie oltre [keep].
    private fun write(tree: Uri, name: String, bytes: ByteArray, keep: Int) {
        val root = DocumentsContract.buildDocumentUriUsingTree(
            tree,
            DocumentsContract.getTreeDocumentId(tree),
        )
        // Il nome è univoco. Non sovrascrivere una copia precedente, neppure in caso di collisione.
        if (children(tree).any { it.first == name }) {
            throw IllegalStateException("Esiste già una copia con questo nome")
        }
        val document = DocumentsContract.createDocument(contentResolver, root, "application/json", name)
            ?: throw IllegalStateException("La cartella scelta non permette di scrivere")
        try {
            contentResolver.openOutputStream(document, "wt")?.use { it.write(bytes) }
                ?: throw IllegalStateException("La cartella scelta non permette di scrivere")
        } catch (e: Exception) {
            runCatching { DocumentsContract.deleteDocument(contentResolver, document) }
            throw e
        }

        val automatic = children(tree)
            .filter { Regex("^baubook_auto_[0-9]{8}_([0-9]{4}|[0-9]{6}_[0-9]+)\\.json$").matches(it.first) }
            .sortedByDescending { it.first }
        val limit = if (keep < 1) 1 else keep
        automatic.drop(limit).forEach { (_, id) ->
            runCatching {
                DocumentsContract.deleteDocument(
                    contentResolver,
                    DocumentsContract.buildDocumentUriUsingTree(tree, id),
                )
            }
        }
    }
}
