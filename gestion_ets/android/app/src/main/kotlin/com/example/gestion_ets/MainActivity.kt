package com.example.gestion_ets

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.security.KeyStore
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    companion object {
        private const val SECURE_STORAGE_CHANNEL = "com.example.gestion_ets/secure_storage"
        private const val MEDIA_PICKER_CHANNEL = "com.example.gestion_ets/media_picker"

        private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
        private const val KEY_ALIAS = "gestion_ets_aes_gcm_key"
        private const val SECURE_PREFS_NAME = "gestion_ets_secure_prefs"
        private const val GCM_IV_LENGTH_BYTES = 12
        private const val GCM_TAG_LENGTH_BITS = 128

        private const val REQ_CAMERA = 4101
        private const val REQ_GALLERY = 4102
        private const val MAX_IMAGE_DIMENSION = 1280
        private const val JPEG_QUALITY = 85
    }

    private var pendingMediaResult: MethodChannel.Result? = null
    private var pendingCameraFile: File? = null
    private var pendingSubfolder: String = "general"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SECURE_STORAGE_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleSecureStorage(call, result)
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA_PICKER_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMediaPicker(call, result)
            }
    }

    // -------------------------------------------------------------------------
    // Almacenamiento cifrado con Android Keystore (AES-256-GCM)
    // -------------------------------------------------------------------------

    private fun handleSecureStorage(call: MethodCall, result: MethodChannel.Result) {
        val prefs = applicationContext.getSharedPreferences(SECURE_PREFS_NAME, Context.MODE_PRIVATE)
        try {
            when (call.method) {
                "write" -> {
                    val key = call.argument<String>("key")
                    val value = call.argument<String>("value")
                    if (key.isNullOrEmpty() || value == null) {
                        result.error("INVALID_ARGS", "Llave y valor son obligatorios", null)
                        return
                    }
                    val encrypted = encryptValue(value)
                    prefs.edit().putString(key, encrypted).apply()
                    result.success(null)
                }

                "read" -> {
                    val key = call.argument<String>("key")
                    if (key.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "Llave obligatoria", null)
                        return
                    }
                    val stored = prefs.getString(key, null)
                    if (stored == null) {
                        result.success(null)
                        return
                    }
                    result.success(decryptValue(stored))
                }

                "delete" -> {
                    val key = call.argument<String>("key")
                    if (key.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "Llave obligatoria", null)
                        return
                    }
                    prefs.edit().remove(key).apply()
                    result.success(null)
                }

                "deleteAll" -> {
                    prefs.edit().clear().apply()
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("SECURE_STORAGE_ERROR", e.message ?: "Error de cifrado seguro", null)
        }
    }

    private fun getOrCreateSecretKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        val existing = keyStore.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry
        if (existing != null) {
            return existing.secretKey
        }
        val keyGenerator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE_PROVIDER)
        val spec = KeyGenParameterSpec.Builder(
            KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        keyGenerator.init(spec)
        return keyGenerator.generateKey()
    }

    private fun encryptValue(plainText: String): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateSecretKey())
        val iv = cipher.iv
        val cipherBytes = cipher.doFinal(plainText.toByteArray(Charsets.UTF_8))
        val combined = ByteArray(iv.size + cipherBytes.size)
        System.arraycopy(iv, 0, combined, 0, iv.size)
        System.arraycopy(cipherBytes, 0, combined, iv.size, cipherBytes.size)
        return Base64.encodeToString(combined, Base64.NO_WRAP)
    }

    private fun decryptValue(encoded: String): String? {
        return try {
            val combined = Base64.decode(encoded, Base64.NO_WRAP)
            if (combined.size <= GCM_IV_LENGTH_BYTES) {
                return null
            }
            val iv = combined.copyOfRange(0, GCM_IV_LENGTH_BYTES)
            val cipherBytes = combined.copyOfRange(GCM_IV_LENGTH_BYTES, combined.size)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(
                Cipher.DECRYPT_MODE,
                getOrCreateSecretKey(),
                GCMParameterSpec(GCM_TAG_LENGTH_BITS, iv)
            )
            String(cipher.doFinal(cipherBytes), Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }

    // -------------------------------------------------------------------------
    // Hardware nativo: Cámara y Galería (Photo Picker / SAF + compresión)
    // -------------------------------------------------------------------------

    private fun handleMediaPicker(call: MethodCall, result: MethodChannel.Result) {
        if (pendingMediaResult != null) {
            result.error("BUSY", "Ya hay una captura o selección de imagen en curso", null)
            return
        }
        val subfolder = sanitizeSubfolder(call.argument<String>("subfolder"))
        pendingSubfolder = subfolder

        when (call.method) {
            "pickFromCamera" -> launchCamera(result)
            "pickFromGallery" -> launchGallery(result)
            else -> result.notImplemented()
        }
    }

    private fun launchCamera(result: MethodChannel.Result) {
        try {
            val cameraDir = File(cacheDir, "camera").apply { mkdirs() }
            val tempFile = File(cameraDir, "capture_${UUID.randomUUID()}.jpg")
            val photoUri = FileProvider.getUriForFile(
                this,
                "$packageName.etsfileprovider",
                tempFile
            )
            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                putExtra(MediaStore.EXTRA_OUTPUT, photoUri)
                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            pendingMediaResult = result
            pendingCameraFile = tempFile
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_CAMERA)
        } catch (_: ActivityNotFoundException) {
            pendingMediaResult = null
            pendingCameraFile?.delete()
            pendingCameraFile = null
            result.error("NO_CAMERA", "No se encontró una aplicación de cámara en el dispositivo", null)
        } catch (e: Exception) {
            pendingMediaResult = null
            pendingCameraFile?.delete()
            pendingCameraFile = null
            result.error("CAMERA_ERROR", e.message ?: "No fue posible abrir la cámara", null)
        }
    }

    private fun launchGallery(result: MethodChannel.Result) {
        try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                    type = "image/*"
                }
            } else {
                Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "image/*"
                }
            }
            pendingMediaResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_GALLERY)
        } catch (_: ActivityNotFoundException) {
            pendingMediaResult = null
            result.error("NO_GALLERY", "No se encontró una galería o selector de imágenes", null)
        } catch (e: Exception) {
            pendingMediaResult = null
            result.error("GALLERY_ERROR", e.message ?: "No fue posible abrir la galería", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQ_CAMERA && requestCode != REQ_GALLERY) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        val callback = pendingMediaResult
        val tempFile = pendingCameraFile
        val subfolder = pendingSubfolder
        pendingMediaResult = null
        pendingCameraFile = null

        if (callback == null) {
            tempFile?.delete()
            return
        }

        if (resultCode != Activity.RESULT_OK) {
            tempFile?.delete()
            callback.success(null)
            return
        }

        try {
            val savedPath = when (requestCode) {
                REQ_CAMERA -> {
                    if (tempFile != null && tempFile.exists() && tempFile.length() > 0L) {
                        saveOptimizedImageFromFile(tempFile, subfolder)
                    } else {
                        null
                    }
                }

                REQ_GALLERY -> {
                    val uri = data?.data
                    if (uri != null) {
                        saveOptimizedImageFromUri(uri, subfolder)
                    } else {
                        null
                    }
                }

                else -> null
            }
            tempFile?.delete()
            callback.success(savedPath)
        } catch (e: Exception) {
            tempFile?.delete()
            callback.error("MEDIA_SAVE_ERROR", e.message ?: "No fue posible guardar la imagen", null)
        }
    }

    private fun saveOptimizedImageFromFile(source: File, subfolder: String): String {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(source.absolutePath, bounds)
        val options = BitmapFactory.Options().apply {
            inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight)
        }
        val bitmap = BitmapFactory.decodeFile(source.absolutePath, options)
            ?: throw IllegalStateException("No se pudo decodificar la fotografía")
        val orientation = readOrientation { ExifInterface(source.absolutePath) }
        return writeBitmapToMediaDir(applyOrientation(bitmap, orientation), subfolder)
    }

    private fun saveOptimizedImageFromUri(uri: Uri, subfolder: String): String {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream, null, bounds)
        }
        val options = BitmapFactory.Options().apply {
            inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight)
        }
        val bitmap = contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream, null, options)
        } ?: throw IllegalStateException("No se pudo leer la imagen seleccionada")
        // ExifInterface(InputStream) existe desde Android 7 (API 24).
        val orientation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            readOrientation {
                contentResolver.openInputStream(uri)?.use { ExifInterface(it) }
            }
        } else {
            ExifInterface.ORIENTATION_NORMAL
        }
        return writeBitmapToMediaDir(applyOrientation(bitmap, orientation), subfolder)
    }

    /**
     * Orientación guardada en los datos EXIF de la foto. Muchas cámaras (p. ej.
     * Samsung) guardan la foto vertical "acostada" y anotan aquí que hay que
     * girarla. BitmapFactory no la aplica y al volver a guardar el JPEG se
     * pierde, por eso la foto se veía girada.
     */
    private fun readOrientation(abrir: () -> ExifInterface?): Int =
        try {
            abrir()?.getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            ) ?: ExifInterface.ORIENTATION_NORMAL
        } catch (e: Exception) {
            ExifInterface.ORIENTATION_NORMAL
        }

    /** Gira o voltea el bitmap según [orientation] para que quede derecho. */
    private fun applyOrientation(bitmap: Bitmap, orientation: Int): Bitmap {
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.postScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.postRotate(90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.postRotate(270f)
                matrix.postScale(-1f, 1f)
            }
            else -> return bitmap
        }
        val girado = Bitmap.createBitmap(
            bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true,
        )
        if (girado != bitmap) {
            bitmap.recycle()
        }
        return girado
    }

    private fun writeBitmapToMediaDir(bitmap: Bitmap, subfolder: String): String {
        val targetDir = File(File(filesDir, "media"), subfolder).apply { mkdirs() }
        val destination = File(targetDir, "img_${UUID.randomUUID()}.jpg")
        try {
            FileOutputStream(destination).use { out ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, JPEG_QUALITY, out)
            }
        } finally {
            bitmap.recycle()
        }
        return destination.absolutePath
    }

    private fun calculateInSampleSize(width: Int, height: Int): Int {
        var sample = 1
        if (width <= 0 || height <= 0) {
            return sample
        }
        var currentW = width
        var currentH = height
        while (currentW > MAX_IMAGE_DIMENSION || currentH > MAX_IMAGE_DIMENSION) {
            currentW /= 2
            currentH /= 2
            sample *= 2
        }
        return sample.coerceAtLeast(1)
    }

    private fun sanitizeSubfolder(raw: String?): String {
        val clean = raw?.replace(Regex("[^a-zA-Z0-9_-]"), "") ?: ""
        return clean.ifEmpty { "general" }
    }
}
