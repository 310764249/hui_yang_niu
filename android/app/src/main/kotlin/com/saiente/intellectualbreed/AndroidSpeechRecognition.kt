package com.saiente.intellectualbreed

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal class AndroidSpeechRecognition(private val context: Context) {
    private val handler = Handler(Looper.getMainLooper())
    private val finishOnTimeout = Runnable { finish() }
    private var recognizer: SpeechRecognizer? = null
    private var pendingStop: MethodChannel.Result? = null
    private var transcript = ""
    private var errorMessage: String? = null
    private var finished = false

    fun handleCall(call: MethodCall, reply: MethodChannel.Result) {
        when (call.method) {
            "start" -> start(reply)
            "stop" -> stop(reply)
            "cancel" -> {
                cancel()
                reply.success(null)
            }
            else -> reply.notImplemented()
        }
    }

    private fun start(reply: MethodChannel.Result) {
        cancel()
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            reply.error("unavailable", "设备的系统语音识别不可用", null)
            return
        }

        try {
            val session = SpeechRecognizer.createSpeechRecognizer(context)
            recognizer = session
            session.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) = Unit
                override fun onBeginningOfSpeech() = Unit
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit
                override fun onEndOfSpeech() = Unit
                override fun onEvent(eventType: Int, params: Bundle?) = Unit

                override fun onPartialResults(results: Bundle?) {
                    if (recognizer === session && !finished) updateTranscript(results)
                }

                override fun onResults(results: Bundle?) {
                    if (recognizer !== session || finished) return
                    updateTranscript(results)
                    finish()
                }

                override fun onError(error: Int) {
                    if (recognizer !== session || finished) return
                    errorMessage = when (error) {
                        SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> null
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "请允许使用麦克风后再试"
                        else -> "系统语音识别失败，请稍后重试"
                    }
                    finish()
                }
            })
            session.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            })
            reply.success(null)
        } catch (error: RuntimeException) {
            cancel()
            reply.error("start_failed", "无法启动系统语音识别，请重试", null)
        }
    }

    private fun updateTranscript(results: Bundle?) {
        val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
        if (!text.isNullOrBlank()) transcript = text
    }

    private fun stop(reply: MethodChannel.Result) {
        val session = recognizer
        if (session == null || finished) {
            replyWithTranscript(reply)
            return
        }
        pendingStop = reply
        handler.postDelayed(finishOnTimeout, 3000)
        try {
            session.stopListening()
        } catch (error: RuntimeException) {
            errorMessage = "无法结束系统语音识别，请重试"
            finish()
        }
    }

    private fun finish() {
        handler.removeCallbacks(finishOnTimeout)
        finished = true
        pendingStop?.let(::replyWithTranscript)
        pendingStop = null
    }

    private fun replyWithTranscript(reply: MethodChannel.Result) {
        val error = errorMessage
        if (transcript.isEmpty() && error != null) reply.error("recognition_failed", error, null)
        else reply.success(transcript)
    }

    fun cancel() {
        handler.removeCallbacks(finishOnTimeout)
        val session = recognizer
        recognizer = null
        session?.destroy()
        pendingStop?.success(transcript)
        pendingStop = null
        transcript = ""
        errorMessage = null
        finished = false
    }
}
