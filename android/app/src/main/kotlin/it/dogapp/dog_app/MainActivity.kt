package it.dogapp.dog_app

import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// BauBook: oltre a Flutter, espone un piccolo canale per scrivere le copie
/// automatiche in una cartella scelta dall'utente con lo Storage Access
/// Framework (content://). Il permesso viene chiesto in scrittura e reso
/// persistente dal picker, così il salvataggio funziona anche dopo il riavvio.
class MainActivity : FlutterActivity() {
    private val channelName = "it.baubook.app/saf"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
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
        val existing = children(tree).firstOrNull { it.first == name }
        val document = if (existing != null) {
            DocumentsContract.buildDocumentUriUsingTree(tree, existing.second)
        } else {
            DocumentsContract.createDocument(contentResolver, root, "application/json", name)
                ?: throw IllegalStateException("La cartella scelta non permette di scrivere")
        }
        contentResolver.openOutputStream(document, "wt")?.use { it.write(bytes) }
            ?: throw IllegalStateException("La cartella scelta non permette di scrivere")

        val automatic = children(tree)
            .filter { it.first.startsWith("baubook_auto_") && it.first.endsWith(".json") }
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
