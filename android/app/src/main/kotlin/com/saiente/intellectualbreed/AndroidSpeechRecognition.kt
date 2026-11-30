package com.saiente.intellectualbreed

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal class AndroidSpeechRecognition(
    private val context: Context,
    private val onInterrupted: (String, String) -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper())
    private val failOnStartTimeout = Runnable {
        failStart("start_timeout", "麦克风启动超时，请重试")
    }
    private val finishOnTimeout = Runnable {
        errorMessage = "获取系统语音识别结果超时，请重试"
        finish()
    }
    private var recognizer: SpeechRecognizer? = null
    private var pendingStart: MethodChannel.Result? = null
    private var pendingStop: MethodChannel.Result? = null
    private var transcript = ""
    private var errorMessage: String? = null
    private var finished = false
    private var endOfSpeech = false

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
        if (context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            reply.error("permission_denied", "请允许使用麦克风后再试", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            reply.error("unavailable", "设备的系统语音识别不可用", null)
            return
        }

        pendingStart = reply
        try {
            val session = SpeechRecognizer.createSpeechRecognizer(context)
            recognizer = session
            session.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) = markReady(session)
                override fun onBeginningOfSpeech() = markReady(session)
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit
                override fun onEndOfSpeech() {
                    if (recognizer !== session || finished) return
                    endOfSpeech = true
                    scheduleFinishTimeout()
                }
                override fun onEvent(eventType: Int, params: Bundle?) = Unit

                override fun onPartialResults(results: Bundle?) {
                    if (recognizer !== session || finished) return
                    updateTranscript(results)
                    if (transcript.isNotEmpty()) markReady(session)
                }

                override fun onResults(results: Bundle?) {
                    if (recognizer !== session || finished) return
                    updateTranscript(results)
                    if (pendingStart != null && transcript.isEmpty()) {
                        failStart("start_failed", "麦克风未能启动，请重试")
                        return
                    }
                    markReady(session)
                    finish()
                }

                override fun onError(error: Int) {
                    if (recognizer !== session || finished) return
                    val message = when (error) {
                        SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> null
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "请允许使用麦克风后再试"
                        SpeechRecognizer.ERROR_AUDIO -> "麦克风录音失败，请检查系统麦克风开关后重试"
                        else -> "系统语音识别失败，请稍后重试"
                    }
                    if (pendingStart != null) {
                        val code = if (error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) {
                            "permission_denied"
                        } else {
                            "start_failed"
                        }
                        failStart(code, message ?: "麦克风未能启动，请重试")
                        return
                    }
                    errorMessage = message ?: if (transcript.isNotEmpty()) "系统语音识别提前结束" else null
                    finish()
                }
            })
            handler.postDelayed(failOnStartTimeout, 4000)
            session.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            })
        } catch (error: RuntimeException) {
            failStart("start_failed", "无法启动系统语音识别，请重试")
        }
    }

    private fun markReady(session: SpeechRecognizer) {
        if (recognizer !== session || finished) return
        val reply = pendingStart ?: return
        pendingStart = null
        handler.removeCallbacks(failOnStartTimeout)
        reply.success(null)
    }

    private fun failStart(code: String, message: String) {
        val reply = pendingStart ?: return
        pendingStart = null
        reply.error(code, message, null)
        cancel()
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
        scheduleFinishTimeout()
        if (endOfSpeech) return
        try {
            session.stopListening()
        } catch (error: RuntimeException) {
            errorMessage = "无法结束系统语音识别，请重试"
            finish()
        }
    }

    private fun scheduleFinishTimeout() {
        handler.removeCallbacks(finishOnTimeout)
        handler.postDelayed(finishOnTimeout, 5000)
    }

    private fun finish() {
        handler.removeCallbacks(finishOnTimeout)
        if (pendingStart != null) {
            failStart("start_failed", errorMessage ?: "麦克风未能启动，请重试")
            return
        }
        finished = true
        val reply = pendingStop
        pendingStop = null
        if (reply != null) {
            replyWithTranscript(reply)
        } else {
            val message = errorMessage ?: "系统语音识别提前结束"
            errorMessage = message
            onInterrupted(message, transcript)
        }
    }

    private fun replyWithTranscript(reply: MethodChannel.Result) {
        val error = errorMessage
        if (error != null) reply.error("recognition_failed", error, transcript)
        else reply.success(transcript)
    }

    fun cancel() {
        handler.removeCallbacks(failOnStartTimeout)
        handler.removeCallbacks(finishOnTimeout)
        val session = recognizer
        recognizer = null
        pendingStart?.error("cancelled", "录音已取消", null)
        pendingStart = null
        pendingStop?.success(transcript)
        pendingStop = null
        transcript = ""
        errorMessage = null
        finished = false
        endOfSpeech = false
        session?.destroy()
    }
}
