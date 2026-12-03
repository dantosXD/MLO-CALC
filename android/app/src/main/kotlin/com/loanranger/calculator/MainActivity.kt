package com.loanranger.calculator

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.loanranger.calculator/package_installer"
    private val backupChannelName = "com.loanranger.calculator/backup_files"
    private val agentAttachmentsChannelName = "com.loanranger.calculator/agent_attachments"
    private val requestPickBackupFile = 4101
    private val requestSaveBackupFile = 4102
    private val requestPickAgentFiles = 4103
    private val requestCaptureAgentPhoto = 4104
    private val maxBackupBytes = 5 * 1024 * 1024
    private val defaultMaxAttachmentBytes = 15 * 1024 * 1024

    private var pendingBackupResult: MethodChannel.Result? = null
    private var pendingBackupContent: String? = null
    private var pendingAgentResult: MethodChannel.Result? = null
    private var pendingAgentMaxBytes: Int = defaultMaxAttachmentBytes
    private var pendingAgentMaxCount: Int = 5
    private var pendingCameraFile: File? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "canRequestPackageInstalls" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        result.success(packageManager.canRequestPackageInstalls())
                    } else {
                        result.success(true)
                    }
                }
                "openInstallPermissionSetting" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        try {
                            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                val fallbackIntent = Intent(Settings.ACTION_SECURITY_SETTINGS).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(fallbackIntent)
                                result.success(true)
                            } catch (e2: Exception) {
                                result.error("OPEN_SETTINGS_FAILED", e2.localizedMessage, null)
                            }
                        }
                    } else {
                        result.success(true)
                    }
                }
                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath == null) {
                        result.error("INVALID_PATH", "File path cannot be null", null)
                        return@setMethodCallHandler
                    }
                    val file = File(filePath)
                    if (!file.exists() || file.length() <= 0L) {
                        result.error("FILE_NOT_FOUND", "APK file does not exist or is empty at $filePath", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val uri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            file
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            clipData = ClipData.newRawUri("", uri)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_FAILED", e.localizedMessage, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, backupChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickTextFile" -> {
                    if (pendingBackupResult != null) {
                        result.error("BUSY", "Another file picker request is already active.", null)
                        return@setMethodCallHandler
                    }
                    pendingBackupResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        putExtra(
                            Intent.EXTRA_MIME_TYPES,
                            arrayOf(
                                "application/json",
                                "application/x-yaml",
                                "text/yaml",
                                "text/plain",
                                "application/octet-stream"
                            )
                        )
                    }
                    try {
                        startActivityForResult(intent, requestPickBackupFile)
                    } catch (e: Exception) {
                        pendingBackupResult = null
                        result.error("PICKER_FAILED", e.localizedMessage, null)
                    }
                }
                "saveTextFile" -> {
                    if (pendingBackupResult != null) {
                        result.error("BUSY", "Another file save request is already active.", null)
                        return@setMethodCallHandler
                    }
                    val fileName = call.argument<String>("fileName") ?: "mlo_calc_backup.json"
                    val mimeType = call.argument<String>("mimeType") ?: "application/json"
                    val content = call.argument<String>("content") ?: ""
                    pendingBackupResult = result
                    pendingBackupContent = content
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = mimeType
                        putExtra(Intent.EXTRA_TITLE, fileName)
                    }
                    try {
                        startActivityForResult(intent, requestSaveBackupFile)
                    } catch (e: Exception) {
                        pendingBackupResult = null
                        pendingBackupContent = null
                        result.error("SAVE_FAILED", e.localizedMessage, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, agentAttachmentsChannelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickFiles" -> {
                    if (pendingAgentResult != null) {
                        result.error("BUSY", "Another attachment request is already active.", null)
                        return@setMethodCallHandler
                    }
                    pendingAgentResult = result
                    pendingAgentMaxBytes = call.argument<Int>("maxBytes") ?: defaultMaxAttachmentBytes
                    pendingAgentMaxCount = call.argument<Int>("maxCount") ?: 5
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                        putExtra(
                            Intent.EXTRA_MIME_TYPES,
                            arrayOf("image/*", "application/pdf")
                        )
                    }
                    try {
                        startActivityForResult(intent, requestPickAgentFiles)
                    } catch (e: Exception) {
                        pendingAgentResult = null
                        result.error("PICKER_FAILED", e.localizedMessage, null)
                    }
                }
                "capturePhoto" -> {
                    if (pendingAgentResult != null) {
                        result.error("BUSY", "Another attachment request is already active.", null)
                        return@setMethodCallHandler
                    }
                    pendingAgentMaxBytes = call.argument<Int>("maxBytes") ?: defaultMaxAttachmentBytes
                    try {
                        val photoFile = File.createTempFile("agent_capture_", ".jpg", cacheDir)
                        val photoUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            photoFile
                        )
                        pendingAgentResult = result
                        pendingCameraFile = photoFile
                        val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                            putExtra(MediaStore.EXTRA_OUTPUT, photoUri)
                            addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivityForResult(intent, requestCaptureAgentPhoto)
                    } catch (e: Exception) {
                        pendingAgentResult = null
                        pendingCameraFile?.delete()
                        pendingCameraFile = null
                        result.error("CAMERA_FAILED", e.localizedMessage, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == requestPickBackupFile) {
            val result = pendingBackupResult
            pendingBackupResult = null
            if (result == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                result.success(null)
                return
            }
            val uri = data.data!!
            try {
                val bytes = contentResolver.openInputStream(uri)?.use { stream ->
                    val buffer = stream.readNBytes(maxBackupBytes + 1)
                    if (buffer.size > maxBackupBytes) {
                        result.error("FILE_TOO_LARGE", "Backup file exceeds 5 MB limit.", null)
                        return
                    }
                    buffer
                } ?: ByteArray(0)
                val name = resolveDisplayName(uri) ?: "backup.json"
                result.success(
                    mapOf(
                        "name" to name,
                        "content" to bytes.toString(Charsets.UTF_8)
                    )
                )
            } catch (e: Exception) {
                result.error("READ_FAILED", e.localizedMessage, null)
            }
            return
        }

        if (requestCode == requestSaveBackupFile) {
            val result = pendingBackupResult
            val content = pendingBackupContent
            pendingBackupResult = null
            pendingBackupContent = null
            if (result == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                result.success(false)
                return
            }
            val uri = data.data!!
            try {
                contentResolver.openOutputStream(uri)?.use { stream ->
                    stream.write((content ?: "").toByteArray(Charsets.UTF_8))
                } ?: throw IllegalStateException("Unable to open output stream")
                result.success(true)
            } catch (e: Exception) {
                result.error("WRITE_FAILED", e.localizedMessage, null)
            }
            return
        }

        if (requestCode == requestPickAgentFiles) {
            val result = pendingAgentResult
            val maxBytes = pendingAgentMaxBytes
            val maxCount = pendingAgentMaxCount
            pendingAgentResult = null
            if (result == null) return
            if (resultCode != Activity.RESULT_OK || data == null) {
                result.success(emptyList<Map<String, Any?>>())
                return
            }
            try {
                val uris = mutableListOf<Uri>()
                val clip = data.clipData
                if (clip != null) {
                    for (i in 0 until clip.itemCount) {
                        val itemUri = clip.getItemAt(i).uri
                        if (itemUri != null) uris.add(itemUri)
                    }
                } else if (data.data != null) {
                    uris.add(data.data!!)
                }

                val files = mutableListOf<Map<String, Any?>>()
                for (uri in uris.take(maxCount)) {
                    val bytes = readUriBytesUpTo(uri, maxBytes) ?: continue
                    val name = resolveDisplayName(uri) ?: "attachment"
                    val mime = contentResolver.getType(uri)
                    files.add(
                        mapOf(
                            "name" to name,
                            "mimeType" to mime,
                            "bytes" to bytes
                        )
                    )
                }
                result.success(files)
            } catch (e: Exception) {
                result.error("READ_FAILED", e.localizedMessage, null)
            }
            return
        }

        if (requestCode == requestCaptureAgentPhoto) {
            val result = pendingAgentResult
            val maxBytes = pendingAgentMaxBytes
            val photoFile = pendingCameraFile
            pendingAgentResult = null
            pendingCameraFile = null
            if (result == null) {
                photoFile?.delete()
                return
            }
            if (resultCode != Activity.RESULT_OK || photoFile == null || !photoFile.exists()) {
                photoFile?.delete()
                result.success(null)
                return
            }
            try {
                val len = photoFile.length()
                if (len <= 0L || len > maxBytes.toLong()) {
                    photoFile.delete()
                    result.success(null)
                    return
                }
                val bytes = photoFile.readBytes()
                val name = photoFile.name
                photoFile.delete()
                result.success(
                    mapOf(
                        "name" to name,
                        "mimeType" to "image/jpeg",
                        "bytes" to bytes
                    )
                )
            } catch (e: Exception) {
                photoFile.delete()
                result.error("CAMERA_READ_FAILED", e.localizedMessage, null)
            }
            return
        }

        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun readUriBytesUpTo(uri: Uri, maxBytes: Int): ByteArray? {
        return contentResolver.openInputStream(uri)?.use { stream ->
            val buffer = stream.readNBytes(maxBytes + 1)
            if (buffer.isEmpty() || buffer.size > maxBytes) null else buffer
        }
    }

    private fun resolveDisplayName(uri: Uri): String? {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) return cursor.getString(idx)
            }
        }
        return uri.lastPathSegment
    }
}

