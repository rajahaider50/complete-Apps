package pk.homigocare.patient

import android.Manifest
import android.app.AlertDialog
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.CalendarContract
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * HomigoNative MethodChannel implementation (`pk.homigocare/native`, §11.1).
 */
class MainActivity : FlutterActivity() {

    private val channelName = "pk.homigocare/native"
    private val ioExecutor = Executors.newSingleThreadExecutor()

    private var pendingReminderArgs: PendingReminder? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    private data class PendingReminder(
        val id: String,
        val title: String,
        val body: String,
        val triggerMs: Long,
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ReminderWorker.ensureChannel(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
                when (call.method) {
                    "compressImage" -> handleCompressImage(call, result)
                    "openDialer" -> handleOpenDialer(call, result)
                    "shareText" -> handleShareText(call, result)
                    "addToCalendar" -> handleAddToCalendar(call, result)
                    "scheduleReminder" -> handleScheduleReminder(call, result)
                    "cancelReminder" -> handleCancelReminder(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun handleCompressImage(call: MethodCall, result: MethodChannel.Result) {
        val path = call.argument<String>("path").orEmpty()
        val maxBytes = call.argument<Int>("maxBytes") ?: (500 * 1024)
        val maxSide = call.argument<Int>("maxSide") ?: 1080
        if (path.isBlank()) {
            result.error("INVALID_PATH", "Image path is required", null)
            return
        }
        ioExecutor.execute {
            runCatching {
                ImageCompressionHelper.compressImage(
                    inputPath = path,
                    cacheDir = cacheDir,
                    maxBytes = maxBytes,
                    maxSide = maxSide,
                )
            }.onSuccess { outPath ->
                runOnUiThread { result.success(outPath) }
            }.onFailure { err ->
                runOnUiThread {
                    result.error("COMPRESS_FAILED", err.message ?: "Compression failed", null)
                }
            }
        }
    }

    private fun handleOpenDialer(call: MethodCall, result: MethodChannel.Result) {
        val rawNumber = call.argument<String>("number").orEmpty().trim()
        if (rawNumber.isBlank()) {
            result.success(false)
            return
        }
        val intent = Intent(Intent.ACTION_DIAL).apply {
            data = Uri.parse("tel:$rawNumber")
        }
        val ok = runCatching {
            startActivity(intent)
            true
        }.getOrDefault(false)
        result.success(ok)
    }

    private fun handleShareText(call: MethodCall, result: MethodChannel.Result) {
        val text = call.argument<String>("text").orEmpty()
        if (text.isBlank()) {
            result.success(false)
            return
        }
        val sendIntent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        val ok = runCatching {
            startActivity(Intent.createChooser(sendIntent, "Share via"))
            true
        }.getOrDefault(false)
        result.success(ok)
    }

    private fun handleAddToCalendar(call: MethodCall, result: MethodChannel.Result) {
        val title = call.argument<String>("title").orEmpty()
        val description = call.argument<String>("description").orEmpty()
        val startMs = call.argument<Number>("startMs")?.toLong() ?: System.currentTimeMillis()
        val endMs = call.argument<Number>("endMs")?.toLong() ?: (startMs + 30 * 60 * 1000L)
        val location = call.argument<String>("location").orEmpty()

        val intent = Intent(Intent.ACTION_INSERT).apply {
            data = CalendarContract.Events.CONTENT_URI
            putExtra(CalendarContract.Events.TITLE, title)
            putExtra(CalendarContract.Events.DESCRIPTION, description)
            putExtra(CalendarContract.Events.EVENT_LOCATION, location)
            putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, startMs)
            putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMs)
        }
        val ok = runCatching {
            startActivity(intent)
            true
        }.getOrDefault(false)
        result.success(ok)
    }

    private fun handleScheduleReminder(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id").orEmpty()
        val title = call.argument<String>("title").orEmpty()
        val body = call.argument<String>("body").orEmpty()
        val triggerMs = call.argument<Number>("triggerMs")?.toLong() ?: 0L

        if (id.isBlank()) {
            result.success(false)
            return
        }

        val reminder = PendingReminder(id, title, body, triggerMs)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            pendingReminderArgs = reminder
            pendingPermissionResult = result
            AlertDialog.Builder(this)
                .setTitle("Enable appointment reminders")
                .setMessage("Homigo Care uses notifications to remind you 1 hour before your upcoming home healthcare visit.")
                .setPositiveButton("Allow") { _, _ ->
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        REQ_POST_NOTIFICATIONS,
                    )
                }
                .setNegativeButton("Not now") { _, _ ->
                    pendingReminderArgs = null
                    pendingPermissionResult?.success(false)
                    pendingPermissionResult = null
                }
                .setCancelable(false)
                .show()
            return
        }

        enqueueWorkManagerReminder(reminder)
        result.success(true)
    }

    private fun enqueueWorkManagerReminder(reminder: PendingReminder) {
        val delayMs = (reminder.triggerMs - System.currentTimeMillis()).coerceAtLeast(0L)
        val input = Data.Builder()
            .putString(ReminderWorker.KEY_ID, reminder.id)
            .putString(ReminderWorker.KEY_TITLE, reminder.title)
            .putString(ReminderWorker.KEY_BODY, reminder.body)
            .build()

        val request = OneTimeWorkRequestBuilder<ReminderWorker>()
            .setInitialDelay(delayMs, TimeUnit.MILLISECONDS)
            .setInputData(input)
            .addTag(workTag(reminder.id))
            .build()

        WorkManager.getInstance(applicationContext).enqueueUniqueWork(
            workTag(reminder.id),
            ExistingWorkPolicy.REPLACE,
            request,
        )
    }

    private fun handleCancelReminder(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id").orEmpty()
        if (id.isBlank()) {
            result.success(false)
            return
        }
        WorkManager.getInstance(applicationContext).cancelUniqueWork(workTag(id))
        result.success(true)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted =
                grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val pending = pendingReminderArgs
            val res = pendingPermissionResult
            pendingReminderArgs = null
            pendingPermissionResult = null
            if (granted && pending != null) {
                enqueueWorkManagerReminder(pending)
                res?.success(true)
            } else {
                res?.success(false)
            }
        }
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }

    private fun workTag(id: String) = "homigo_patient_reminder_$id"

    companion object {
        private const val REQ_POST_NOTIFICATIONS = 4202
    }
}
