package com.emilshain.taskies

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingChat: String? = null
    private var speech: SpeechRecognizer? = null
    private var pendingSpeechStart = false

    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState == null) {
            val extra = intent?.getStringExtra("open_chat")
            if (extra != null && channel == null) pendingChat = extra
        }
        super.onCreate(savedInstanceState)
        if (channel != null) flushPendingChat()
    }

    override fun onDestroy() {
        speech?.destroy()
        speech = null
        super.onDestroy()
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
                "getSecret" -> result.success(readSecret(call.argument<String>("key") ?: ""))
                "setSecret" -> {
                    writeSecret(
                        call.argument<String>("key") ?: "",
                        call.argument<String>("value") ?: ""
                    )
                    result.success(true)
                }
                "startSpeech" -> {
                    startSpeechFlow()
                    result.success(true)
                }
                "stopSpeech" -> {
                    speech?.stopListening()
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

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_AUDIO && pendingSpeechStart) {
            pendingSpeechStart = false
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                startSpeech()
            } else {
                emitSpeechStatus("denied")
            }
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

    // ---------------------------------------------------------------- Secure storage
    // AES-256-GCM with a key that never leaves the Android Keystore. The
    // encrypted blob (iv + ciphertext) is kept in private shared preferences.
    private fun secretPrefs() = getSharedPreferences("taskies_secure", Context.MODE_PRIVATE)

    private fun masterKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getEntry(KEY_ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        gen.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build()
        )
        return gen.generateKey()
    }

    private fun writeSecret(key: String, value: String) {
        if (key.isEmpty()) return
        try {
            if (value.isEmpty()) {
                secretPrefs().edit().remove(key).apply()
                return
            }
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, masterKey())
            val ct = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
            val blob = Base64.encodeToString(cipher.iv + ct, Base64.NO_WRAP)
            secretPrefs().edit().putString(key, blob).apply()
        } catch (_: Exception) {
            // Keep whatever was stored before if the keystore fails.
        }
    }

    private fun readSecret(key: String): String {
        if (key.isEmpty()) return ""
        return try {
            val blob = secretPrefs().getString(key, null) ?: return ""
            val bytes = Base64.decode(blob, Base64.NO_WRAP)
            if (bytes.size < 13) return ""
            val iv = bytes.copyOfRange(0, 12)
            val ct = bytes.copyOfRange(12, bytes.size)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, masterKey(), GCMParameterSpec(128, iv))
            String(cipher.doFinal(ct), Charsets.UTF_8)
        } catch (_: Exception) {
            ""
        }
    }

    // ---------------------------------------------------------------- Speech input
    private fun startSpeechFlow() {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            pendingSpeechStart = true
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_AUDIO)
            return
        }
        startSpeech()
    }

    private fun startSpeech() {
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            emitSpeechStatus("unavailable")
            return
        }
        try {
            speech?.destroy()
            val recognizer = SpeechRecognizer.createSpeechRecognizer(this)
            speech = recognizer
            recognizer.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    emitSpeechStatus("listening")
                }

                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}

                override fun onError(error: Int) {
                    if (error == SpeechRecognizer.ERROR_NO_MATCH || error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT) {
                        emitSpeechStatus("done")
                    } else {
                        emitSpeechStatus("error")
                    }
                }

                override fun onResults(results: Bundle?) {
                    emitSpeechResults(results)
                    emitSpeechStatus("done")
                }

                override fun onPartialResults(partialResults: Bundle?) {
                    emitSpeechResults(partialResults)
                }

                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            recognizer.startListening(intent)
        } catch (_: Exception) {
            emitSpeechStatus("unavailable")
        }
    }

    private fun emitSpeechResults(results: Bundle?) {
        val list = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION) ?: return
        val text = list.firstOrNull() ?: return
        if (text.isNotEmpty()) channel?.invokeMethod("onSpeechResult", mapOf("text" to text))
    }

    private fun emitSpeechStatus(status: String) {
        channel?.invokeMethod("onSpeechStatus", mapOf("status" to status))
    }

    companion object {
        private const val KEY_ALIAS = "taskies_secret_key"
        private const val REQ_AUDIO = 4101
    }
}
