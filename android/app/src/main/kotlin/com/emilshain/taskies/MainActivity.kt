package com.emilshain.taskies

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingChat: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState == null) {
            val extra = intent?.getStringExtra("open_chat")
            if (extra != null && channel == null) pendingChat = extra
        }
        super.onCreate(savedInstanceState)
        if (channel != null) flushPendingChat()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.emilshain.taskies/native"
        )
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "openApp" -> result.success(openApp(call.argument<String>("package")))
                "openMain" -> {
                    val character = call.argument<String>("character")
                    val intent = Intent(this, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                        if (character != null) putExtra("open_chat", character)
                    }
                    startActivity(intent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        // An open_chat extra may have arrived before the Dart side was ready.
        flushPendingChat()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val extra = intent.getStringExtra("open_chat")
        if (extra != null) {
            intent.removeExtra("open_chat")
            emitOpenChat(extra)
        }
    }

    private fun flushPendingChat() {
        val chat = pendingChat ?: return
        pendingChat = null
        emitOpenChat(chat)
    }

    private fun emitOpenChat(character: String) {
        channel?.invokeMethod("openChat", mapOf("character" to character))
    }

    private fun openApp(pkg: String?): Boolean {
        if (pkg.isNullOrBlank()) return false
        return try {
            val intent = packageManager.getLaunchIntentForPackage(pkg) ?: return false
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }
}
