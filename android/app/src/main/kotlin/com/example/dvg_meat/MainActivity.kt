package com.example.dvg_meat

import android.Manifest
import android.content.ContentValues
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
	private data class PendingPdfSave(
		val fileName: String,
		val bytes: ByteArray,
		val result: MethodChannel.Result,
	)

	private var pendingPdfSave: PendingPdfSave? = null

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)
		MethodChannel(
			flutterEngine.dartExecutor.binaryMessenger,
			"com.example.dvg_meat/downloads",
		).setMethodCallHandler { call, result ->
			if (call.method == "savePdf") {
				savePdf(call, result)
			} else {
				result.notImplemented()
			}
		}
	}

	private fun savePdf(call: MethodCall, result: MethodChannel.Result) {
		val fileName = call.argument<String>("fileName")
		val bytes = call.argument<ByteArray>("bytes")
		if (fileName.isNullOrBlank() || fileName.contains('/') ||
			fileName.contains('\\') || bytes == null
		) {
			result.error("invalid_pdf", "The PDF data is invalid.", null)
			return
		}

		if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
			checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) !=
			PackageManager.PERMISSION_GRANTED
		) {
			pendingPdfSave = PendingPdfSave(fileName, bytes, result)
			requestPermissions(
				arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
				WRITE_STORAGE_PERMISSION_REQUEST,
			)
			return
		}

		writePdf(fileName, bytes, result)
	}

	private fun writePdf(
		fileName: String,
		bytes: ByteArray,
		result: MethodChannel.Result,
	) {
		var insertedUri: Uri? = null
		try {
			if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
				val values = ContentValues().apply {
					put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
					put(MediaStore.MediaColumns.MIME_TYPE, "application/pdf")
					put(
						MediaStore.MediaColumns.RELATIVE_PATH,
						"${Environment.DIRECTORY_DOWNLOADS}/DVG Meat",
					)
					put(MediaStore.MediaColumns.IS_PENDING, 1)
				}
				val uri = contentResolver.insert(
					MediaStore.Downloads.EXTERNAL_CONTENT_URI,
					values,
				) ?: throw IOException("Could not create the download file.")
				insertedUri = uri
				contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
					?: throw IOException("Could not write the download file.")
				val published = ContentValues().apply {
					put(MediaStore.MediaColumns.IS_PENDING, 0)
				}
				contentResolver.update(uri, published, null, null)
				result.success(uri.toString())
			} else {
				@Suppress("DEPRECATION")
				val downloadsDirectory = Environment.getExternalStoragePublicDirectory(
					Environment.DIRECTORY_DOWNLOADS,
				)
				val appDirectory = File(downloadsDirectory, "DVG Meat")
				if (!appDirectory.exists() && !appDirectory.mkdirs()) {
					throw IOException("Could not create the Downloads folder.")
				}
				val file = File(appDirectory, fileName)
				file.writeBytes(bytes)
				result.success(file.absolutePath)
			}
		} catch (error: Exception) {
			insertedUri?.let { contentResolver.delete(it, null, null) }
			result.error(
				"save_failed",
				error.message ?: "Could not save the PDF.",
				null,
			)
		}
	}

	@Suppress("DEPRECATION")
	override fun onRequestPermissionsResult(
		requestCode: Int,
		permissions: Array<out String>,
		grantResults: IntArray,
	) {
		super.onRequestPermissionsResult(requestCode, permissions, grantResults)
		if (requestCode != WRITE_STORAGE_PERMISSION_REQUEST) return

		val pending = pendingPdfSave ?: return
		pendingPdfSave = null
		if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
			writePdf(pending.fileName, pending.bytes, pending.result)
		} else {
			pending.result.error(
				"permission_denied",
				"Storage permission is required to save the PDF.",
				null,
			)
		}
	}

	private companion object {
		const val WRITE_STORAGE_PERMISSION_REQUEST = 8421
	}
}
