import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intellectual_breed/app/services/colors.dart';
import 'package:intellectual_breed/app/widgets/toast.dart';

import '../services/tencent_asr_service.dart';
import '../services/voice_recognition_service.dart';

class ChatInputWidget extends StatefulWidget {
  final ValueChanged<String> onSend;
  final bool enabled;
  final VoiceRecognitionService? voiceRecognitionService;

  const ChatInputWidget({
    super.key,
    required this.onSend,
    this.enabled = true,
    this.voiceRecognitionService,
  });

  @override
  State<ChatInputWidget> createState() => _ChatInputWidgetState();
}

class _ChatInputWidgetState extends State<ChatInputWidget> {
  static const _waitingHint = '正在生成回答…';
  static const _minimumRecordingDuration = Duration(seconds: 1);

  final TextEditingController _controller = TextEditingController();
  final FocusNode _textFocusNode = FocusNode();
  final Stopwatch _recordingTime =
      GestureBinding.instance.samplingClock.stopwatch();
  late final VoiceRecognitionService _asrService =
      widget.voiceRecognitionService ?? VoiceRecognitionService();
  final OverlayPortalController _recordingOverlay = OverlayPortalController();
  StreamSubscription<String>? _transcriptSubscription;
  bool _isVoiceMode = false;
  bool _isRequestingPermission = false;
  int? _voicePointer;
  bool _voicePressCancelled = false;
  bool _isListening = false;
  bool _isStarting = false;

  @override
  void didUpdateWidget(covariant ChatInputWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.enabled || widget.enabled) return;

    _textFocusNode.unfocus();
    _voicePointer = null;
    _voicePressCancelled = true;
    if (_recordingOverlay.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _recordingOverlay.isShowing) _recordingOverlay.hide();
      });
    }
    unawaited(_stopSpeechRecognition());
  }

  void _sendText() {
    if (!widget.enabled || _isListening || _isStarting) return;
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSend(text);
    _controller.clear();
  }

  Future<void> _toggleInputMode() async {
    if (!widget.enabled ||
        _isRequestingPermission ||
        _isStarting ||
        _isListening) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (_isVoiceMode) {
      setState(() => _isVoiceMode = false);
      return;
    }

    setState(() => _isRequestingPermission = true);
    try {
      await _asrService.requestMicrophonePermission();
      if (!mounted ||
          !widget.enabled ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      _isVoiceMode = true;
    } catch (error) {
      if (mounted &&
          widget.enabled &&
          ModalRoute.of(context)?.isCurrent != false) {
        Toast.show(_errorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _isRequestingPermission = false);
    }
  }

  void _onVoicePressDown(PointerDownEvent event) {
    if (!widget.enabled ||
        event.buttons != kPrimaryButton ||
        _voicePointer != null ||
        _isStarting ||
        _isListening) {
      return;
    }
    _voicePointer = event.pointer;
    _voicePressCancelled = false;
  }

  Future<void> _onVoiceLongPress() async {
    if (!widget.enabled || !_isVoiceMode || _voicePointer == null) return;

    unawaited(HapticFeedback.mediumImpact());
    _recordingOverlay.show();
    await _startSpeechRecognition();
  }

  Future<void> _onVoicePressEnd(PointerEvent event) async {
    if (event.pointer != _voicePointer) return;
    _voicePointer = null;
    _voicePressCancelled = event is PointerCancelEvent || !_isListening;
    _recordingOverlay.hide();
    if (_isListening) {
      await _stopSpeechRecognition();
    } else if (_isStarting && event is PointerUpEvent) {
      _showShortRecordingHint();
    }
  }

  Future<void> _startSpeechRecognition() async {
    FocusScope.of(context).unfocus();
    setState(() => _isStarting = true);
    _transcriptSubscription ??= _asrService.transcripts.listen(
      null,
      onError: (Object error) async {
        if (!mounted || !widget.enabled || !_isListening || _isStarting) return;
        _recordingOverlay.hide();
        _voicePointer = null;
        await _stopSpeechRecognition(interruption: error);
      },
    );

    try {
      await _asrService.start();
      if (!mounted) return;
      if (_voicePointer == null ||
          !widget.enabled ||
          ModalRoute.of(context)?.isCurrent == false) {
        if (_recordingOverlay.isShowing) _recordingOverlay.hide();
        await _asrService.cancel();
        return;
      }
      _isListening = true;
      _recordingTime
        ..reset()
        ..start();
    } catch (error) {
      if (!mounted) return;
      if (_recordingOverlay.isShowing) _recordingOverlay.hide();
      if (widget.enabled && !_voicePressCancelled) {
        Toast.show(_errorMessage(error));
      }
      _voicePointer = null;
      if (error is MicrophonePermissionException) _isVoiceMode = false;
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  Future<void> _stopSpeechRecognition({Object? interruption}) async {
    if (!_isListening || _isStarting) return;
    _recordingTime.stop();
    if (interruption == null &&
        !_voicePressCancelled &&
        _recordingTime.elapsed < _minimumRecordingDuration) {
      _showShortRecordingHint();
      _voicePressCancelled = true;
    }
    setState(() => _isStarting = true);
    String? message;
    try {
      if (_voicePressCancelled) {
        await _asrService.cancel();
        return;
      }
      if (interruption != null) {
        try {
          await _asrService.cancel();
        } finally {
          throw interruption;
        }
      }
      final transcript = (await _asrService.stop()).trim();
      if (!mounted) return;
      if (!widget.enabled ||
          _voicePressCancelled ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      if (transcript.isEmpty) {
        Toast.show('未识别到语音，请按住重试');
      } else {
        message = transcript;
      }
    } catch (error) {
      if (mounted &&
          widget.enabled &&
          !_voicePressCancelled &&
          ModalRoute.of(context)?.isCurrent != false) {
        final partial =
            error is TencentAsrInterruptedException
                ? error.transcript.trim()
                : '';
        if (partial.isEmpty) {
          Toast.show(_errorMessage(error));
        } else {
          final previous = _controller.text.trimRight();
          final draft = previous.isEmpty ? partial : '$previous\n$partial';
          _controller.value = TextEditingValue(
            text: draft,
            selection: TextSelection.collapsed(offset: draft.length),
          );
          _isVoiceMode = false;
          Toast.show('语音识别中断，已保留识别文字，请核对后发送');
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isListening = false;
          _isStarting = false;
        });
      }
    }
    if (mounted && message != null) widget.onSend(message);
  }

  void _showShortRecordingHint() {
    if (widget.enabled && ModalRoute.of(context)?.isCurrent != false) {
      Toast.show('录音时间过短，请在「正在录音」后说话至少 1 秒');
    }
  }

  String _errorMessage(Object error) {
    if (error is TencentAsrException) return error.message;
    return '语音识别失败，请稍后重试';
  }

  @override
  void dispose() {
    _transcriptSubscription?.cancel();
    unawaited(_asrService.dispose());
    _controller.dispose();
    _textFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              tooltip: _isVoiceMode ? '键盘输入' : '语音输入',
              onPressed:
                  widget.enabled && !_isRequestingPermission
                      ? _toggleInputMode
                      : null,
              icon: Icon(
                _isVoiceMode ? Icons.keyboard_alt_outlined : Icons.mic_none,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child:
                  _isVoiceMode
                      ? OverlayPortal(
                        controller: _recordingOverlay,
                        overlayChildBuilder: _buildRecordingIndicator,
                        child: _buildVoiceInput(),
                      )
                      : _buildTextInput(),
            ),
            if (!_isVoiceMode) ...[
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: '发送',
                style: IconButton.styleFrom(
                  backgroundColor: SaienteColors.blue275CF3,
                  foregroundColor: Colors.white,
                ),
                onPressed:
                    widget.enabled && !_isListening && !_isStarting
                        ? _sendText
                        : null,
                icon: const Icon(Icons.send, size: 20),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTextInput() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: TextField(
          controller: _controller,
          focusNode: _textFocusNode,
          enabled: widget.enabled && !_isListening && !_isStarting,
          minLines: 1,
          maxLines: 4,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => _sendText(),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: widget.enabled ? '请输入内容...' : _waitingHint,
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
          ),
        ),
      ),
    );
  }

  Widget _buildVoiceInput() {
    final isBusy = widget.enabled && _isStarting;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onVoicePressDown,
      onPointerUp: _onVoicePressEnd,
      onPointerCancel: _onVoicePressEnd,
      child: GestureDetector(
        onLongPress: widget.enabled ? _onVoiceLongPress : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color:
                _isListening
                    ? const Color(0xFFE4EAF3)
                    : const Color(0xFFF5F5F5),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color:
                  _isListening
                      ? const Color(0xFF9DB7DA)
                      : const Color(0xFFE5E5E5),
            ),
          ),
          child:
              isBusy
                  ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : Text(
                    !widget.enabled
                        ? _waitingHint
                        : _isListening
                        ? '松开结束'
                        : '按住说话',
                    style: TextStyle(
                      color:
                          widget.enabled
                              ? const Color(0xFF333333)
                              : Colors.grey,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
        ),
      ),
    );
  }

  Widget _buildRecordingIndicator(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: const Color(0xED171C28),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.mic, color: Colors.white, size: 32),
                  const SizedBox(height: 8),
                  Text(
                    _isListening ? '正在录音' : '正在启动录音…',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
