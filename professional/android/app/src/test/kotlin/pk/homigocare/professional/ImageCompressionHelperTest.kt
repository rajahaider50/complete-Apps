package pk.homigocare.professional

import androidx.exifinterface.media.ExifInterface
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ImageCompressionHelperTest {

    @Test
    fun `calculateInSampleSize scales down large dimensions by powers of two`() {
        assertEquals(1, ImageCompressionHelper.calculateInSampleSize(800, 600, 1080))
        assertEquals(2, ImageCompressionHelper.calculateInSampleSize(4320, 3240, 1080))
        assertEquals(4, ImageCompressionHelper.calculateInSampleSize(8640, 6480, 1080))
    }

    @Test
    fun `computeTargetDimensions preserves aspect ratio within maxSide`() {
        val landscape = ImageCompressionHelper.computeTargetDimensions(2160, 1080, 1080)
        assertEquals(1080, landscape.width)
        assertEquals(540, landscape.height)

        val portrait = ImageCompressionHelper.computeTargetDimensions(1080, 2160, 1080)
        assertEquals(540, portrait.width)
        assertEquals(1080, portrait.height)

        val smaller = ImageCompressionHelper.computeTargetDimensions(600, 600, 1080)
        assertEquals(600, smaller.width)
        assertEquals(600, smaller.height)
    }

    @Test
    fun `exifToDegrees maps orientation tags accurately`() {
        assertEquals(90f to false, ImageCompressionHelper.exifToDegrees(ExifInterface.ORIENTATION_ROTATE_90))
        assertEquals(180f to false, ImageCompressionHelper.exifToDegrees(ExifInterface.ORIENTATION_ROTATE_180))
        assertEquals(270f to false, ImageCompressionHelper.exifToDegrees(ExifInterface.ORIENTATION_ROTATE_270))
        assertEquals(0f to true, ImageCompressionHelper.exifToDegrees(ExifInterface.ORIENTATION_FLIP_HORIZONTAL))
        assertTrue(ImageCompressionHelper.exifToDegrees(ExifInterface.ORIENTATION_NORMAL) == (0f to false))
    }
}
