package it.dogapp.dog_app

import android.content.ContentProvider
import android.content.ContentValues
import android.content.res.AssetFileDescriptor
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import org.json.JSONObject
import java.io.FileNotFoundException

/** Read-only provider exposing only the bundled, public Muffin sticker pack. */
class MuffinStickerProvider : ContentProvider() {
    private val directory = "flutter_assets/assets/stickers/"
    private val pack by lazy {
        JSONObject(requireNotNull(context).assets.open(directory + "pack.json")
            .bufferedReader().use { it.readText() })
    }
    private val identifier get() = pack.getString("identifier")
    private val stickers get() = pack.getJSONArray("stickers")

    override fun onCreate() = true

    private fun metadata() = MatrixCursor(arrayOf(
        "sticker_pack_identifier", "sticker_pack_name", "sticker_pack_publisher",
        "sticker_pack_icon", "android_play_store_link", "ios_app_download_link",
        "sticker_pack_publisher_email", "sticker_pack_publisher_website",
        "sticker_pack_privacy_policy_website", "sticker_pack_license_agreement_website",
        "image_data_version", "whatsapp_will_not_cache_stickers", "animated_sticker_pack"
    )).apply {
        addRow(arrayOf(identifier, pack.getString("name"), pack.getString("publisher"),
            pack.getString("tray_image_file"), "https://play.google.com/store/apps/details?id=it.baubook.app",
            "", "", "", "", "", pack.getString("image_data_version"), 0, 0))
    }

    override fun query(uri: Uri, projection: Array<out String>?, selection: String?,
        selectionArgs: Array<out String>?, sortOrder: String?): Cursor? {
        val path = uri.pathSegments
        val cursor = when {
            path == listOf("metadata") || path == listOf("metadata", identifier) -> metadata()
            path == listOf("stickers", identifier) -> MatrixCursor(arrayOf(
                "sticker_file_name", "sticker_emoji", "sticker_accessibility_text"
            )).apply {
                for (i in 0 until stickers.length()) {
                    val sticker = stickers.getJSONObject(i)
                    val emojis = sticker.getJSONArray("emojis")
                    addRow(arrayOf(sticker.getString("image_file"),
                        (0 until emojis.length()).joinToString(",") { emojis.getString(it) },
                        sticker.getString("accessibility_text")))
                }
            }
            else -> null
        }
        cursor?.setNotificationUri(requireNotNull(context).contentResolver, uri)
        return cursor
    }

    private fun assetName(uri: Uri): String? {
        val path = uri.pathSegments
        if (path.size != 3 || path[0] != "stickers_asset" || path[1] != identifier) return null
        val file = path[2]
        return if (file == pack.getString("tray_image_file") ||
            (0 until stickers.length()).any { stickers.getJSONObject(it).getString("image_file") == file }
        ) file else null
    }

    override fun openAssetFile(uri: Uri, mode: String): AssetFileDescriptor {
        if (mode != "r") throw FileNotFoundException("Read only")
        val file = assetName(uri) ?: throw FileNotFoundException("Unknown sticker")
        return requireNotNull(context).assets.openFd(directory + file)
    }

    override fun getType(uri: Uri): String? {
        val path = uri.pathSegments
        val authority = uri.authority
        return when {
            path == listOf("metadata") -> "vnd.android.cursor.dir/vnd.$authority.metadata"
            path == listOf("metadata", identifier) -> "vnd.android.cursor.item/vnd.$authority.metadata"
            path == listOf("stickers", identifier) -> "vnd.android.cursor.dir/vnd.$authority.stickers"
            assetName(uri)?.endsWith(".webp") == true -> "image/webp"
            assetName(uri)?.endsWith(".png") == true -> "image/png"
            else -> null
        }
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri? = throw UnsupportedOperationException()
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int = throw UnsupportedOperationException()
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = throw UnsupportedOperationException()
}
