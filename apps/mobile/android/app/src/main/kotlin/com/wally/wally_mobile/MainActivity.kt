package com.wally.wally_mobile

import android.content.Intent
import android.os.Bundle
import com.wally.wally_mobile.sms.SmsBridgePlugin
import com.wally.wally_mobile.sms.ToSortNotifier
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    private var smsBridgePlugin: SmsBridgePlugin? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureSortTxnIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureSortTxnIntent(intent)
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
}
