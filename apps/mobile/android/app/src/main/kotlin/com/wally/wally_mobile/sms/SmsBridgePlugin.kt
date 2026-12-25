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
import android.view.WindowManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.lang.ref.WeakReference
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.atomic.AtomicReference

/**
 * Native MethodChannel bridge ("com.wally/sms_bridge") exposing runtime SMS permission helpers,
 * paged inbox cursor access, pending broadcast queue draining, To Sort notifications, Android
 * share sheets, and daily WorkManager scheduling.
 * Contains zero SMS parsing and zero logging of SMS contents.
 */
class SmsBridgePlugin(
    private val appContext: Context,
    messenger: BinaryMessenger,
    private val activity: Activity? = null,
    private val onLiveDrainComplete: ((Boolean) -> Unit)? = null,
    pendingNotificationAction: Map<String, Any?>? = null,
    private val onNotificationActionComplete: ((Boolean, Boolean, String?) -> Unit)? = null,
    private val onDailyReminderComplete: ((DailyReminderContent?) -> Unit)? = null,
) : MethodChannel.MethodCallHandler {

    constructor(activity: Activity, messenger: BinaryMessenger) : this(
        appContext = activity.applicationContext,
        messenger = messenger,
        activity = activity,
    )

    private val channel = MethodChannel(messenger, CHANNEL_NAME)
    private val cursorStore = SmsCursorStore.forContentResolver(appContext.contentResolver)
    private val pendingQueue = PendingSmsQueue(PendingSmsQueue.defaultFile(appContext))
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var disposed = false
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null
    private var hadRationaleBeforeRequest = false
    private var pendingNotificationActionRef =
        AtomicReference<Map<String, Any?>?>(pendingNotificationAction)

    init {
        channel.setMethodCallHandler(this)
        if (activity != null) {
            activeUiPlugin = WeakReference(this)
        }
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
            "checkNotificationPermission" -> {
                result.success(ToSortNotifier.areNotificationsAllowed(appContext))
            }
            "requestNotificationPermission" -> handleRequestNotificationPermission(result)
            "openNotificationSettings" -> result.success(launchNotificationSettings())
            "postToSortNotification" -> handlePostToSortNotification(call, result)
            "postSortedConfirmationNotification" -> handlePostSortedConfirmationNotification(call, result)
            "cancelToSortNotification" -> handleCancelToSortNotification(call, result)
            "consumeInitialSortTxnId" -> result.success(pendingSortTxnId.getAndSet(null))
            "consumePendingNotificationAction" -> result.success(pendingNotificationActionRef.getAndSet(null))
            "completeNotificationAction" -> {
                val success = call.argument<Boolean>("success") ?: false
                val dbChanged = call.argument<Boolean>("databaseChanged") ?: false
                val txnId = call.argument<String>("txnId")?.trim()?.takeIf { it.isNotEmpty() }
                onNotificationActionComplete?.invoke(success, dbChanged, txnId)
                result.success(null)
            }
            "shareText" -> handleShareText(call, result)
            "shareFile" -> handleShareFile(call, result)
            "clearPendingSmsQueue" -> runOnIo(result) {
                pendingQueue.clearAll()
                null
            }
            "canAuthenticateBiometric" -> result.success(canAuthenticateWithDevice())
            "authenticateBiometric" -> handleAuthenticateBiometric(call, result)
            "setScreenSecure" -> handleSetScreenSecure(call, result)
            "completeLiveDrain" -> {
                val success = call.argument<Boolean>("success") ?: false
                onLiveDrainComplete?.invoke(success)
                result.success(null)
            }
            "setDailyReminder" -> handleSetDailyReminder(call, result)
            "checkDailyReminderAllowed" -> {
                result.success(DailyReminderNotifier.isAllowed(appContext))
            }
            "consumeReminderTarget" -> result.success(pendingReminderTarget.getAndSet(null))
            "completeDailyReminder" -> {
                val title = call.argument<String>("title")
                val target = call.argument<String>("target")
                onDailyReminderComplete?.invoke(
                    if (title.isNullOrBlank() || target.isNullOrBlank()) {
                        null
                    } else {
                        DailyReminderContent(title = title, target = target)
                    },
                )
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        @Suppress("UNUSED_PARAMETER") permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode == REQUEST_CODE_NOTIFICATIONS) {
            val result = pendingNotificationPermissionResult ?: return true
            pendingNotificationPermissionResult = null
            result.success(hasNotificationPermission())
            return true
        }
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
                val act = activity
                val hasRationaleAfter = act != null && ActivityCompat.shouldShowRequestPermissionRationale(
                    act,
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
        pendingNotificationPermissionResult = null
        hadRationaleBeforeRequest = false
        if (activeUiPlugin?.get() === this) {
            activeUiPlugin = null
        }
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
        val act = activity
        if (act == null) {
            result.error("NO_ACTIVITY", "An Activity is required to request SMS permissions.", null)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "An SMS permission request is already active.", null)
            return
        }
        pendingPermissionResult = result
        hadRationaleBeforeRequest = ActivityCompat.shouldShowRequestPermissionRationale(
            act,
            Manifest.permission.READ_SMS,
        )
        ActivityCompat.requestPermissions(act, SMS_PERMISSIONS, REQUEST_CODE_SMS)
    }

    private fun launchAppSettings(): Boolean {
        val targetContext: Context = activity ?: appContext
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", targetContext.packageName, null),
        )
        if (activity == null) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            targetContext.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun handleRequestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(ToSortNotifier.areNotificationsAllowed(appContext))
            return
        }
        if (hasNotificationPermission()) {
            result.success(true)
            return
        }
        val act = activity
        if (act == null) {
            result.success(false)
            return
        }
        if (pendingNotificationPermissionResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "A notification permission request is already active.", null)
            return
        }
        pendingNotificationPermissionResult = result
        ActivityCompat.requestPermissions(
            act,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE_NOTIFICATIONS,
        )
    }

    private fun launchNotificationSettings(): Boolean {
        val targetContext: Context = activity ?: appContext
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
            putExtra(Settings.EXTRA_APP_PACKAGE, targetContext.packageName)
            if (activity == null) {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        }
        return try {
            targetContext.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            launchAppSettings()
        }
    }

    private fun handlePostToSortNotification(call: MethodCall, result: MethodChannel.Result) {
        val txnId = call.argument<String>("txnId")?.trim()
        val amountFormatted = call.argument<String>("amountFormatted")?.trim()
        val counterpartyName = call.argument<String>("counterpartyName")
        val hideAmounts = call.argument<Boolean>("hideAmounts") ?: false
        val rawSuggestions = call.argument<List<*>>("suggestions").orEmpty()
        val suggestions = rawSuggestions.mapNotNull { entry ->
            val map = entry as? Map<*, *> ?: return@mapNotNull null
            val id = (map["id"] as? String)?.trim()?.takeIf { it.isNotEmpty() }
                ?: return@mapNotNull null
            val name = (map["name"] as? String)?.trim()?.takeIf { it.isNotEmpty() }
                ?: return@mapNotNull null
            ToSortNotifier.CategoryAction(id = id, name = name)
        }
        if (txnId.isNullOrEmpty() || amountFormatted.isNullOrEmpty()) {
            result.error("INVALID_ARGS", "txnId and amountFormatted are required.", null)
            return
        }
        ToSortNotifier.notify(
            context = appContext,
            txnId = txnId,
            amountFormatted = amountFormatted,
            counterpartyName = counterpartyName,
            hideAmounts = hideAmounts,
            suggestions = suggestions,
        )
        result.success(null)
    }

    private fun handlePostSortedConfirmationNotification(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val categoryName = call.argument<String>("categoryName")?.trim()
        val txnId = call.argument<String>("txnId")?.trim()
        val priorCategoryId = call.argument<String>("priorCategoryId")?.trim()
        val priorUserEdited = call.argument<Boolean>("priorUserEdited") ?: false
        val priorEditedAt = call.argument<Number>("priorEditedAt")?.toLong()
        val priorUpdatedAt = call.argument<Number>("priorUpdatedAt")?.toLong()
        val expectedUpdatedAt = call.argument<Number>("expectedUpdatedAt")?.toLong()
        if (categoryName.isNullOrEmpty() ||
            txnId.isNullOrEmpty() ||
            priorCategoryId.isNullOrEmpty() ||
            priorUpdatedAt == null ||
            expectedUpdatedAt == null
        ) {
            result.error("INVALID_ARGS", "Invalid confirmation notification arguments.", null)
            return
        }
        ToSortNotifier.notifySortedConfirmation(
            context = appContext,
            categoryName = categoryName,
            undoSnapshot = ToSortNotifier.UndoSnapshot(
                txnId = txnId,
                priorCategoryId = priorCategoryId,
                priorUserEdited = priorUserEdited,
                priorEditedAt = priorEditedAt,
                priorUpdatedAt = priorUpdatedAt,
                expectedUpdatedAt = expectedUpdatedAt,
            ),
        )
        result.success(null)
    }

    private fun handleCancelToSortNotification(call: MethodCall, result: MethodChannel.Result) {
        val txnId = call.argument<String>("txnId")?.trim()
        if (!txnId.isNullOrEmpty()) {
            ToSortNotifier.cancel(appContext, txnId)
        }
        result.success(null)
    }

    private fun handleSetDailyReminder(call: MethodCall, result: MethodChannel.Result) {
        val minuteOfDay = call.argument<Number>("minuteOfDay")?.toInt()
        if (minuteOfDay != null && minuteOfDay !in 0..DailyReminderRules.LAST_MINUTE_OF_DAY) {
            result.error("INVALID_ARGS", "minuteOfDay must be a minute of the day.", null)
            return
        }
        runOnIo(result) {
            DailyReminderWorker.set(appContext, minuteOfDay)
            null
        }
    }

    private fun handleShareText(call: MethodCall, result: MethodChannel.Result) {
        val text = call.argument<String>("text")
        if (text.isNullOrBlank()) {
            result.error("INVALID_ARGS", "text must be non-blank.", null)
            return
        }
        val subject = call.argument<String>("subject")
        val sendIntent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            if (!subject.isNullOrBlank()) {
                putExtra(Intent.EXTRA_SUBJECT, subject)
            }
        }
        val chooser = Intent.createChooser(sendIntent, null)
        val targetContext: Context = activity ?: appContext
        if (activity == null) {
            chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            targetContext.startActivity(chooser)
            result.success(null)
        } catch (_: ActivityNotFoundException) {
            result.error("SHARE_UNAVAILABLE", "No app available to share text.", null)
        }
    }

    private fun handleShareFile(call: MethodCall, result: MethodChannel.Result) {
        val filePath = call.argument<String>("filePath")?.trim()
        val mimeType = call.argument<String>("mimeType")?.trim()
        if (filePath.isNullOrEmpty() || mimeType.isNullOrEmpty()) {
            result.error("INVALID_ARGS", "filePath and mimeType are required.", null)
            return
        }
        val file = File(filePath)
        if (!file.exists()) {
            result.error("FILE_NOT_FOUND", "Export file does not exist.", null)
            return
        }
        val subject = call.argument<String>("subject")
        val uri = FileProvider.getUriForFile(
            appContext,
            "${appContext.packageName}.fileprovider",
            file,
        )
        val sendIntent = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, uri)
            if (!subject.isNullOrBlank()) {
                putExtra(Intent.EXTRA_SUBJECT, subject)
            }
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val chooser = Intent.createChooser(sendIntent, null).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (activity == null) {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        }
        val targetContext: Context = activity ?: appContext
        try {
            targetContext.startActivity(chooser)
            result.success(null)
        } catch (_: ActivityNotFoundException) {
            result.error("SHARE_UNAVAILABLE", "No app available to share file.", null)
        }
    }

    private fun handleSetScreenSecure(call: MethodCall, result: MethodChannel.Result) {
        val secure = call.argument<Boolean>("secure") ?: false
        val act = activity
        if (act == null) {
            result.success(null)
            return
        }
        postMain {
            if (secure) {
                act.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            } else {
                act.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
            result.success(null)
        }
    }

    private fun canAuthenticateWithDevice(): Boolean {
        val manager = BiometricManager.from(appContext)
        return manager.canAuthenticate(BIOMETRIC_AUTHENTICATORS) ==
            BiometricManager.BIOMETRIC_SUCCESS
    }

    private fun handleAuthenticateBiometric(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val fragmentActivity = activity as? FragmentActivity
        if (fragmentActivity == null) {
            result.success(false)
            return
        }
        if (!canAuthenticateWithDevice()) {
            result.success(false)
            return
        }
        val reason = call.argument<String>("reason")?.trim()
            ?.takeIf { it.isNotEmpty() }
            ?: "Confirm your identity to continue"

        postMain {
            var settled = false
            val executor = ContextCompat.getMainExecutor(fragmentActivity)
            val prompt = BiometricPrompt(
                fragmentActivity,
                executor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(
                        authResult: BiometricPrompt.AuthenticationResult,
                    ) {
                        if (!settled) {
                            settled = true
                            result.success(true)
                        }
                    }

                    override fun onAuthenticationError(
                        errorCode: Int,
                        errString: CharSequence,
                    ) {
                        if (!settled) {
                            settled = true
                            result.success(false)
                        }
                    }
                },
            )
            val info = BiometricPrompt.PromptInfo.Builder()
                .setTitle("Unlock Wally")
                .setSubtitle(reason)
                .setAllowedAuthenticators(BIOMETRIC_AUTHENTICATORS)
                .build()
            prompt.authenticate(info)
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

    private fun hasNotificationPermission(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(appContext, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    companion object {
        const val CHANNEL_NAME = "com.wally/sms_bridge"
        private const val REQUEST_CODE_SMS = 4107
        private const val REQUEST_CODE_NOTIFICATIONS = 4108
        private const val DEFAULT_PAGE_SIZE = 200
        private val pendingSortTxnId = AtomicReference<String?>(null)
        private val pendingReminderTarget = AtomicReference<String?>(null)
        @Volatile
        private var activeUiPlugin: WeakReference<SmsBridgePlugin>? = null
        private val SMS_PERMISSIONS = arrayOf(
            Manifest.permission.READ_SMS,
            Manifest.permission.RECEIVE_SMS,
        )
        private const val BIOMETRIC_AUTHENTICATORS =
            BiometricManager.Authenticators.BIOMETRIC_WEAK or
                BiometricManager.Authenticators.DEVICE_CREDENTIAL

        fun setPendingSortTxnId(txnId: String?) {
            val cleaned = txnId?.trim()
            if (!cleaned.isNullOrEmpty()) {
                pendingSortTxnId.set(cleaned)
            }
        }

        fun setPendingReminderTarget(target: String) = pendingReminderTarget.set(target)

        fun notifyExternalDatabaseChange(txnId: String?) {
            val plugin = activeUiPlugin?.get() ?: return
            plugin.postMain {
                plugin.channel.invokeMethod("onExternalDatabaseChange", mapOf("txnId" to txnId))
            }
        }
    }
}
