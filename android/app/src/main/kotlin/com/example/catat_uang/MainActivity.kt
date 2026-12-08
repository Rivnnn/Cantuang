package com.example.catat_uang

import android.app.DownloadManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "catat_uang/file_downloader"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "downloadAndOpenPdf", "downloadAndOpenFile" -> {
                    val filePath = call.argument<String>("filePath")
                    val fileName = call.argument<String>("fileName") ?: "laporan.pdf"
                    val mimeType = call.argument<String>("mimeType") ?: "application/pdf"

                    if (filePath.isNullOrEmpty()) {
                        result.error("INVALID_PATH", "Path file tidak boleh kosong", null)
                        return@setMethodCallHandler
                    }

                    try {
                        val savedUri = saveFileToPublicDownloads(filePath, fileName, mimeType)
                        openFileWithIntent(savedUri, mimeType)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("EXPORT_FAILED", "Gagal menyimpan/membuka file: ${e.message}", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun saveFileToPublicDownloads(srcFilePath: String, fileName: String, mimeType: String): Uri {
        val srcFile = File(srcFilePath)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val contentValues = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, mimeType)
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            }

            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, contentValues)
                ?: throw IllegalStateException("Gagal membuat entri MediaStore Downloads")

            resolver.openOutputStream(uri)?.use { out ->
                FileInputStream(srcFile).use { input ->
                    input.copyTo(out)
                }
            }
            return uri
        } else {
            val downloadDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            if (!downloadDir.exists()) {
                downloadDir.mkdirs()
            }
            val destFile = File(downloadDir, fileName)
            srcFile.copyTo(destFile, overwrite = true)

            val downloadManager = getSystemService(Context.DOWNLOAD_SERVICE) as? DownloadManager
            downloadManager?.addCompletedDownload(
                fileName,
                "File berhasil diunduh ke folder Download",
                true,
                mimeType,
                destFile.absolutePath,
                destFile.length(),
                true
            )

            return FileProvider.getUriForFile(this, "$packageName.fileprovider", destFile)
        }
    }

    private fun openFileWithIntent(uri: Uri, mimeType: String) {
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mimeType)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        val chooser = Intent.createChooser(intent, "Buka file dengan...")
        chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(chooser)
    }
}
