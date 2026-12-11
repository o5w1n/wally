package com.wally.wally_mobile.sms

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

/**
 * Native MethodChannel bridge ("com.wally/sms_bridge") exposing runtime SMS permission helpers,
 * paged inbox cursor access, pending broadcast queue draining, and daily WorkManager scheduling.
 * Contains zero SMS parsing and zero logging of SMS contents.
 */
class SmsBridgePlugin(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val appContext: Context = activity.applicationContext
    private val channel = MethodChannel(messenger, CHANNEL_NAME)
    private val cursorStore = SmsCursorStore.forContentResolver(appContext.contentResolver)
    private val pendingQueue = PendingSmsQueue(PendingSmsQueue.defaultFile(appContext))
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var disposed = false
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var hadRationaleBeforeRequest = false

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkPermission" -> {
                result.success(if (hasSmsPermissions()) "granted" else "denied")
            }
            "requestPermission" -> handleRequestPermission(result)
            "openAppSettings" -> result.success(launchAppSettings())
            "openInboxCursor" -> handleOpenInboxCursor(call, result)
            "nextInboxPage" -> handleNextInboxPage(call, result)
            "closeInboxCursor" -> runOnIo(result) {
                cursorStore.close()
                null
            }
            "stagePendingSms" -> runOnIo(result) {
                pendingQueue.stageAll().map { it.toMap() }
            }
            "ackPendingSms" -> runOnIo(result) {
                pendingQueue.ack()
                null
            }
            "scheduleDailyCatchUp" -> runOnIo(result) {
                CatchUpWorker.schedule(appContext)
                null
            }
            else -> result.notImplemented()
        }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        @Suppress("UNUSED_PARAMETER") permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_CODE_SMS) return false
        val result = pendingPermissionResult ?: return true
        val hadRationaleBefore = hadRationaleBeforeRequest
        pendingPermissionResult = null
        hadRationaleBeforeRequest = false

        val outcome = when {
            hasSmsPermissions() -> "granted"
            grantResults.isEmpty() -> "denied"
            else -> {
                // Restricted Settings detection (Android 13+ / API 33+):
                // When a sideloaded APK lacks Restricted Settings clearance, Android immediately
                // denies READ_SMS/RECEIVE_SMS without displaying a system dialog, leaving
                // shouldShowRequestPermissionRationale(READ_SMS) == false both before and after
                // requestPermissions(). When the user is shown the prompt and taps "Don't allow",
                // Android flips the rationale flag to true, which we classify as "denied".
                val hasRationaleAfter = ActivityCompat.shouldShowRequestPermissionRationale(
                    activity,
                    Manifest.permission.READ_SMS,
                )
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    !hadRationaleBefore &&
                    !hasRationaleAfter
                ) {
                    "restricted"
                } else {
                    "denied"
                }
            }
        }
        result.success(outcome)
        return true
    }

    fun dispose() {
        disposed = true
        pendingPermissionResult = null
        hadRationaleBeforeRequest = false
        channel.setMethodCallHandler(null)
        try {
            // Queue close behind any active single-thread IO operation so a cursor opened
            // concurrently with dispose() is always closed without blocking the main thread.
            ioExecutor.execute { cursorStore.close() }
        } catch (_: RejectedExecutionException) {
            cursorStore.close()
        }
        ioExecutor.shutdown()
    }

    private fun handleRequestPermission(result: MethodChannel.Result) {
        if (hasSmsPermissions()) {
            result.success("granted")
            return
        }
        if (pendingPermissionResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "An SMS permission request is already active.", null)
            return
        }
        pendingPermissionResult = result
        hadRationaleBeforeRequest = ActivityCompat.shouldShowRequestPermissionRationale(
            activity,
            Manifest.permission.READ_SMS,
        )
        ActivityCompat.requestPermissions(activity, SMS_PERMISSIONS, REQUEST_CODE_SMS)
    }

    private fun launchAppSettings(): Boolean {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", activity.packageName, null),
        )
        return try {
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun handleOpenInboxCursor(call: MethodCall, result: MethodChannel.Result) {
        val rawSenders = call.argument<List<*>>("senders")
        val senders = rawSenders?.filterIsInstance<String>()?.filter { it.isNotBlank() }.orEmpty()
        if (senders.isEmpty()) {
            result.error("INVALID_ARGS", "senders must be a non-empty list of strings.", null)
            return
        }
        if (!hasReadSmsPermission()) {
            result.error("PERMISSION_DENIED", "READ_SMS permission is required.", null)
            return
        }
        val sinceUtcMs = call.argument<Number>("sinceUtcMs")?.toLong()
        runOnIo(result) {
            cursorStore.open(senders, sinceUtcMs)
        }
    }

    private fun handleNextInboxPage(call: MethodCall, result: MethodChannel.Result) {
        val pageSize = call.argument<Number>("pageSize")?.toInt() ?: DEFAULT_PAGE_SIZE
        if (pageSize <= 0) {
            result.error("INVALID_ARGS", "pageSize must be positive.", null)
            return
        }
        runOnIo(result) {
            cursorStore.nextPage(pageSize).map { it.toMap() }
        }
    }

    private fun <T> runOnIo(result: MethodChannel.Result, block: () -> T) {
        if (disposed) return
        try {
            ioExecutor.execute {
                if (disposed) return@execute
                try {
                    val value = block()
                    if (disposed) {
                        cursorStore.close()
                        return@execute
                    }
                    postMain { result.success(value) }
                } catch (_: SecurityException) {
                    postMain { result.error("PERMISSION_DENIED", "READ_SMS permission is required.", null) }
                } catch (e: IllegalArgumentException) {
                    postMain { result.error("INVALID_ARGS", e.message ?: "Invalid arguments.", null) }
                } catch (e: Exception) {
                    postMain {
                        result.error(
                            "SMS_BRIDGE_ERROR",
                            "SMS bridge operation failed (${e::class.java.simpleName}).",
                            null,
                        )
                    }
                }
            }
        } catch (_: RejectedExecutionException) {
            // Plugin was disposed while scheduling background work.
        }
    }

    private fun postMain(action: () -> Unit) {
        if (disposed) return
        mainHandler.post {
            if (!disposed) {
                action()
            }
        }
    }

    private fun hasReadSmsPermission(): Boolean =
        ContextCompat.checkSelfPermission(appContext, Manifest.permission.READ_SMS) ==
            PackageManager.PERMISSION_GRANTED

    private fun hasSmsPermissions(): Boolean = SMS_PERMISSIONS.all { permission ->
        ContextCompat.checkSelfPermission(appContext, permission) == PackageManager.PERMISSION_GRANTED
    }

    companion object {
        const val CHANNEL_NAME = "com.wally/sms_bridge"
        private const val REQUEST_CODE_SMS = 4107
        private const val DEFAULT_PAGE_SIZE = 200
        private val SMS_PERMISSIONS = arrayOf(
            Manifest.permission.READ_SMS,
            Manifest.permission.RECEIVE_SMS,
        )
    }
}
