package com.saiente.intellectualbreed

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var speechRecognition: AndroidSpeechRecognition? = null
    private var speechChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "intellectual_breed/speech_recognition"
        )
        val recognition = AndroidSpeechRecognition(this) { message, transcript ->
            channel.invokeMethod("interrupted", mapOf("message" to message, "transcript" to transcript))
        }
        speechRecognition = recognition
        speechChannel = channel
        channel.setMethodCallHandler(recognition::handleCall)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        speechRecognition?.cancel()
        speechRecognition = null
        speechChannel?.setMethodCallHandler(null)
        speechChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
