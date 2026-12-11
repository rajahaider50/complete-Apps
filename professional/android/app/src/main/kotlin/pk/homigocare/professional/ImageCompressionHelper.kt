package pk.homigocare.professional

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import androidx.exifinterface.media.ExifInterface
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Pure image sampling, EXIF orientation repair, bounding-box scaling, and
 * size-bounded JPEG compression helper (§11.1).
 */
object ImageCompressionHelper {

    data class Dimensions(val width: Int, val height: Int)

    fun calculateInSampleSize(srcWidth: Int, srcHeight: Int, maxSide: Int): Int {
        var inSampleSize = 1
        if (srcWidth <= 0 || srcHeight <= 0 || maxSide <= 0) return inSampleSize
        while ((srcWidth / inSampleSize) > maxSide * 2 || (srcHeight / inSampleSize) > maxSide * 2) {
            inSampleSize *= 2
        }
        return inSampleSize
    }

    fun computeTargetDimensions(srcWidth: Int, srcHeight: Int, maxSide: Int): Dimensions {
        if (srcWidth <= 0 || srcHeight <= 0 || maxSide <= 0) {
            return Dimensions(srcWidth.coerceAtLeast(1), srcHeight.coerceAtLeast(1))
        }
        val longest = max(srcWidth, srcHeight)
        if (longest <= maxSide) return Dimensions(srcWidth, srcHeight)
        val scale = maxSide.toDouble() / longest.toDouble()
        return Dimensions(
            width = (srcWidth * scale).roundToInt().coerceAtLeast(1),
            height = (srcHeight * scale).roundToInt().coerceAtLeast(1),
        )
    }

    fun exifToDegrees(orientation: Int): Pair<Float, Boolean> = when (orientation) {
        ExifInterface.ORIENTATION_ROTATE_90 -> 90f to false
        ExifInterface.ORIENTATION_ROTATE_180 -> 180f to false
        ExifInterface.ORIENTATION_ROTATE_270 -> 270f to false
        ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> 0f to true
        ExifInterface.ORIENTATION_TRANSVERSE -> 270f to true
        ExifInterface.ORIENTATION_TRANSPOSE -> 90f to true
        else -> 0f to false
    }

    /**
     * Decodes [inputPath] safely, fixes EXIF rotation, scales so max side <= [maxSide],
     * compresses JPEG down until <= [maxBytes] (default 500 KB), and writes to [cacheDir].
     */
    fun compressImage(
        inputPath: String,
        cacheDir: File,
        maxBytes: Int = 500 * 1024,
        maxSide: Int = 1080,
    ): String {
        val sourceFile = File(inputPath)
        require(sourceFile.exists()) { "Image file not found: $inputPath" }

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(inputPath, bounds)
        require(bounds.outWidth > 0 && bounds.outHeight > 0) { "Invalid image bounds" }

        val decodeOpts = BitmapFactory.Options().apply {
            inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight, maxSide)
        }
        var bitmap = BitmapFactory.decodeFile(inputPath, decodeOpts)
            ?: error("Could not decode image: $inputPath")

        // Fix EXIF orientation
        val exif = runCatching { ExifInterface(inputPath) }.getOrNull()
        val orientation = exif?.getAttributeInt(
            ExifInterface.TAG_ORIENTATION,
            ExifInterface.ORIENTATION_NORMAL,
        ) ?: ExifInterface.ORIENTATION_NORMAL
        val (degrees, flipX) = exifToDegrees(orientation)
        if (degrees != 0f || flipX) {
            val matrix = Matrix().apply {
                if (flipX) postScale(-1f, 1f)
                if (degrees != 0f) postRotate(degrees)
            }
            val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
            if (rotated != bitmap) {
                bitmap.recycle()
                bitmap = rotated
            }
        }

        // Scale down to maxSide
        val target = computeTargetDimensions(bitmap.width, bitmap.height, maxSide)
        if (target.width != bitmap.width || target.height != bitmap.height) {
            val scaled = Bitmap.createScaledBitmap(bitmap, target.width, target.height, true)
            if (scaled != bitmap) {
                bitmap.recycle()
                bitmap = scaled
            }
        }

        val compressedBytes = compressBitmapToJpegBudget(bitmap, maxBytes)
        bitmap.recycle()

        if (!cacheDir.exists()) cacheDir.mkdirs()
        val outFile = File(cacheDir, "homigo_compressed_${System.currentTimeMillis()}.jpg")
        FileOutputStream(outFile).use { fos ->
            fos.write(compressedBytes)
            fos.flush()
        }
        return outFile.absolutePath
    }

    internal fun compressBitmapToJpegBudget(bitmap: Bitmap, maxBytes: Int): ByteArray {
        val baos = ByteArrayOutputStream()
        var quality = 90
        bitmap.compress(Bitmap.CompressFormat.JPEG, quality, baos)
        while (baos.size() > maxBytes && quality > 34) {
            baos.reset()
            quality -= 10
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, baos)
        }
        return baos.toByteArray()
    }
}
