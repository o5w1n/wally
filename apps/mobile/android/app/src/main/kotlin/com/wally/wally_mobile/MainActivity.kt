package com.wally.wally_mobile

import android.content.Intent
import android.os.Bundle
import com.wally.wally_mobile.sms.DailyReminderNotifier
import com.wally.wally_mobile.sms.DailyReminderStore
import com.wally.wally_mobile.sms.SmsBridgePlugin
import com.wally.wally_mobile.sms.ToSortNotifier
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    private var smsBridgePlugin: SmsBridgePlugin? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureSortTxnIntent(intent)
        // A rebuilt activity, or one reopened from Recents, still holds the old tap.
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromHistory) captureReminderIntent(intent)
    }

    override fun onStart() {
        super.onStart()
        isVisible = true
        // Its job is done once Wally is open, however it was opened.
        DailyReminderNotifier.cancel(this)
        DailyReminderStore(this).markOpened(System.currentTimeMillis())
    }

    override fun onStop() {
        isVisible = false
        DailyReminderStore(this).markOpened(System.currentTimeMillis())
        super.onStop()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureSortTxnIntent(intent)
        captureReminderIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        smsBridgePlugin?.dispose()
        smsBridgePlugin = SmsBridgePlugin(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    private fun captureSortTxnIntent(intent: Intent?) {
        val txnId = intent?.getStringExtra(ToSortNotifier.EXTRA_SORT_TXN_ID)
        SmsBridgePlugin.setPendingSortTxnId(txnId)
    }

    private fun captureReminderIntent(intent: Intent) {
        intent.getStringExtra(DailyReminderNotifier.EXTRA_TARGET)
            ?.let(SmsBridgePlugin::setPendingReminderTarget)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (smsBridgePlugin?.onRequestPermissionsResult(requestCode, permissions, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        smsBridgePlugin?.dispose()
        smsBridgePlugin = null
        super.onDestroy()
    }

    companion object {
        /** Whether Wally is on screen, read by the reminder worker in the same process. */
        @Volatile
        var isVisible = false
            private set
    }
}
