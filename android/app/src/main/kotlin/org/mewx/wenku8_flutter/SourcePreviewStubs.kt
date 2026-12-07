package org.mewx.wenku8_flutter

import android.app.Activity
import android.net.Uri
import io.flutter.embedding.engine.plugins.FlutterPlugin
import java.io.File

internal class ListeningEnhancementPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
}

internal class LanReadingConfigPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
}

internal class LanDiscoveryPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
}

internal class CustomSpeechConfigPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {}
}

internal class BookPdfImport(private val activity: Activity, private val root: File) {
    fun read(input: Any): Any? = null
}

internal class BookMarkupImport(
    private val root: File,
    private val pdfReader: ((Any) -> Any?)? = null,
)

internal class BookArchiveImport(private val root: File) {
    var documents: BookMarkupImport? = null

    fun prepare(name: String, source: File): List<Map<String, Any?>> =
        if (name.endsWith(".txt", true) || name.endsWith(".epub", true)) {
            listOf(mapOf("name" to name, "path" to source.path))
        } else {
            listOf(mapOf("name" to name, "error" to "当前社区版本仅支持直接导入 TXT 和 EPUB"))
        }

    fun prepare(name: String, input: BookDocumentInput): List<Map<String, Any?>> =
        listOf(mapOf("name" to name, "error" to "当前社区版本仅支持直接导入 TXT 和 EPUB"))

    companion object {
        const val MAX_ARCHIVE: Long = 512L * 1024 * 1024

        fun supported(name: String): Boolean =
            name.endsWith(".txt", true) || name.endsWith(".epub", true)

        fun limit(name: String): Long = MAX_ARCHIVE
    }
}

internal class BookFolderScanner(private val activity: Activity) {
    fun canReadAll(): Boolean = false
    fun selectAll(): Map<String, Any?>? = null
    fun info(): Map<String, Any?>? = null
    fun setAutomatic(value: Boolean) {}
    fun disconnect() {}
    fun scan(): Map<String, Any?> = mapOf(
        "books" to emptyList<Any>(),
        "total" to 0,
        "unchanged" to 0,
        "warnings" to emptyList<String>(),
    )
    fun formats(): Set<String> = setOf("txt", "epub")
    fun setFormats(extensions: List<String>) {}
    fun stage(token: String, root: File, copy: (Uri, File, Long) -> Unit): Map<String, Any?> =
        throw UnsupportedOperationException("当前社区版本未包含目录扫描导入")
    fun link(
        token: String,
        links: BookTextLinks,
        root: File,
        copy: (Uri, File, Long) -> Unit,
    ): Map<String, Any?> =
        throw UnsupportedOperationException("当前社区版本未包含目录扫描导入")
    fun markImported(token: String) {}
    fun finish() {}
    fun select(uri: Uri, flags: Int): Map<String, Any?>? = null
}
