package com.example.call_assistant

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.ContactsContract.CommonDataKinds.Phone
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var picking: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val list = mutableListOf(Manifest.permission.READ_PHONE_STATE,
            Manifest.permission.ANSWER_PHONE_CALLS, Manifest.permission.READ_CALL_LOG,
            Manifest.permission.SEND_SMS)
        if (Build.VERSION.SDK_INT >= 33) list.add(Manifest.permission.POST_NOTIFICATIONS)
        requestPermissions(list.toTypedArray(), 1)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences("calls", MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calls")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "get" -> result.success(prefs.getString(call.arguments as String, null))
                    "set" -> {
                        val a = call.arguments as List<*>
                        prefs.edit().putString(a[0] as String, a[1] as String).apply()
                        result.success(null)
                    }
                    "pickContact" -> {
                        picking?.success(null)
                        picking = result
                        startActivityForResult(Intent(Intent.ACTION_PICK, Phone.CONTENT_URI), 7)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 7) return
        var contact: Map<String, String>? = null
        val uri = data?.data
        if (resultCode == Activity.RESULT_OK && uri != null) {
            contentResolver.query(uri, arrayOf(Phone.DISPLAY_NAME, Phone.NUMBER), null, null, null)?.use {
                if (it.moveToFirst()) contact = mapOf("name" to it.getString(0), "number" to it.getString(1))
            }
        }
        picking?.success(contact)
        picking = null
    }
}
