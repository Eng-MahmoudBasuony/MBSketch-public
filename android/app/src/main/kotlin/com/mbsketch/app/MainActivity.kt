package com.mbsketch.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.CancellationException
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    private class ExportRequest(val source: File, val result: MethodChannel.Result) {
        val cancelled = AtomicBoolean(false)
        val completed = AtomicBoolean(false)
        var copying = false // Main-thread state; stream work uses cancelled only.
    }

    private var channel: MethodChannel? = null
    private var pending: ExportRequest? = null
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var destroyed = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mbsketch/export-file")
        channel!!.setMethodCallHandler { call, result ->
            if (call.method != "save") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (destroyed || pending != null) {
                result.error("export_delivery_busy", "Another export destination is active.", null)
                return@setMethodCallHandler
            }
            try {
                val source = File(call.argument<String>("sourcePath") ?: "").canonicalFile
                val root = cacheDir.canonicalFile
                val name = call.argument<String>("fileName") ?: ""
                val mime = call.argument<String>("mimeType") ?: ""
                require(source.isFile && source.path.startsWith(root.path + File.separator))
                require(name.isNotBlank() && name != "." && name != ".." &&
                    !name.contains('/') && !name.contains('\\') && !name.contains('\u0000'))
                require(mime.isNotBlank() && !mime.contains('\n') && !mime.contains('\r'))
                val request = ExportRequest(source, result)
                pending = request
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = mime
                    putExtra(Intent.EXTRA_TITLE, name)
                    val initial = call.argument<String>("initialDirectory")?.let { Uri.parse(it) }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && initial?.scheme == "content") {
                        putExtra(DocumentsContract.EXTRA_INITIAL_URI, initial)
                    }
                }
                try {
                    startActivityForResult(intent, EXPORT_REQUEST)
                } catch (error: Exception) {
                    finish(request, error = error)
                }
            } catch (error: Exception) {
                result.error("invalid_export_source", "The temporary export file is unavailable.", null)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != EXPORT_REQUEST) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val request = pending ?: return
        if (request.copying) return // A duplicate activity result must not copy twice.
        val destination = data?.data
        if (resultCode != Activity.RESULT_OK || destination == null || destroyed) {
            finish(request)
            return
        }
        request.copying = true
        val resolver = applicationContext.contentResolver
        worker.execute {
            var error: Exception? = null
            try {
                request.source.inputStream().use { input ->
                    val target = resolver.openOutputStream(destination, "w")
                        ?: throw IOException("Export destination cannot be opened.")
                    target.use { output ->
                        val buffer = ByteArray(COPY_BUFFER_BYTES)
                        while (true) {
                            if (request.cancelled.get()) throw CancellationException()
                            val count = input.read(buffer)
                            if (count < 0) break
                            output.write(buffer, 0, count)
                        }
                        output.flush()
                    }
                }
            } catch (failure: Exception) {
                error = failure
                // ACTION_CREATE_DOCUMENT creates a new document. Remove only
                // that partial destination if its bounded copy did not finish.
                try { DocumentsContract.deleteDocument(resolver, destination) } catch (_: Exception) {}
            }
            val failure = error
            main.post {
                if (failure is CancellationException) finish(request)
                else finish(request, if (failure == null) destination else null, failure)
            }
        }
    }

    private fun finish(request: ExportRequest, destination: Uri? = null, error: Exception? = null) {
        if (!request.completed.compareAndSet(false, true)) return
        if (pending === request) pending = null
        if (error == null) request.result.success(destination?.toString())
        else request.result.error("export_delivery_failed", "The export could not be copied.", null)
    }

    override fun onDestroy() {
        destroyed = true
        channel?.setMethodCallHandler(null)
        pending?.let { request ->
            request.cancelled.set(true)
            // A dispatched copy owns its streams until their use blocks close.
            // Its result is completed by the worker only after that cleanup.
            if (!request.copying) finish(request)
        }
        worker.shutdown()
        super.onDestroy()
    }

    private companion object {
        const val EXPORT_REQUEST = 0x4d42
        const val COPY_BUFFER_BYTES = 64 * 1024
    }
}
