import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'tencent_asr_service.dart';

class MicrophonePermissionException extends TencentAsrException {
  const MicrophonePermissionException(super.message);
}

class VoiceRecognitionService {
  VoiceRecognitionService({TencentAsrService? cloud})
    : _cloud = cloud ?? TencentAsrService();

  static const _system = MethodChannel('intellectual_breed/speech_recognition');
  final TencentAsrService _cloud;
  final _systemTranscripts = StreamController<String>.broadcast();
  late final Stream<String> _transcripts = Stream.multi((listener) {
    final cloud = _cloud.transcripts.listen(
      listener.addSync,
      onError: listener.addErrorSync,
    );
    final system = _systemTranscripts.stream.listen(
      listener.addSync,
      onError: listener.addErrorSync,
      onDone: listener.closeSync,
    );
    listener.onCancel = () async {
      await cloud.cancel();
      await system.cancel();
    };
  }, isBroadcast: true);
  bool _usingSystem = false;
  bool _disposed = false;

  Stream<String> get transcripts => _transcripts;

  Future<void> requestMicrophonePermission() async {
    _requireMicrophonePermission(await Permission.microphone.request());
  }

  void _requireMicrophonePermission(PermissionStatus status) {
    if (status.isGranted) return;
    if (status.isPermanentlyDenied) {
      throw const MicrophonePermissionException('请在系统设置中开启应用的麦克风权限');
    }
    if (status.isRestricted) {
      throw const MicrophonePermissionException('系统限制了麦克风访问，请检查设备设置');
    }
    throw const MicrophonePermissionException('请允许使用麦克风后再试');
  }

  Future<void> start() async {
    _requireMicrophonePermission(await Permission.microphone.status);
    if (_disposed) return;
    try {
      await _cloud.start();
    } on TencentAsrAuthorizationException {
      if (_disposed) return;
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) rethrow;
      _usingSystem = true;
      _system.setMethodCallHandler(_handleSystemEvent);
      try {
        await _invokeSystem<void>('start');
      } catch (_) {
        if (_usingSystem) {
          _usingSystem = false;
          _system.setMethodCallHandler(null);
        }
        rethrow;
      }
    }
  }

  Future<String> stop() async {
    if (!_usingSystem) return _cloud.stop();
    try {
      return (await _invokeSystem<String>('stop').timeout(
            const Duration(seconds: 6),
            onTimeout: () => throw const TencentAsrException('获取语音识别结果超时，请重试'),
          ))?.trim() ??
          '';
    } finally {
      await cancel();
    }
  }

  Future<void> _handleSystemEvent(MethodCall call) async {
    if (!_usingSystem || call.method != 'interrupted') return;
    final message = call.arguments as Map;
    _systemTranscripts.addError(
      TencentAsrInterruptedException(
        message['message'] as String,
        message['transcript'] as String,
      ),
    );
  }

  Future<Value?> _invokeSystem<Value>(String method) async {
    try {
      return await _system.invokeMethod<Value>(method);
    } on PlatformException catch (error) {
      if (error.code == 'permission_denied') {
        throw const MicrophonePermissionException('请允许使用麦克风后再试');
      }
      final message = error.message ?? '系统语音识别失败，请稍后重试';
      final partial = error.details;
      if (error.code == 'recognition_failed' &&
          partial is String &&
          partial.isNotEmpty) {
        throw TencentAsrInterruptedException(message, partial);
      }
      throw TencentAsrException(message);
    } on MissingPluginException {
      throw const TencentAsrException('设备的系统语音识别不可用');
    }
  }

  Future<void> cancel() async {
    if (!_usingSystem) {
      await _cloud.cancel();
      return;
    }
    _usingSystem = false;
    _system.setMethodCallHandler(null);
    await _invokeSystem<void>('cancel');
  }

  Future<void> dispose() async {
    _disposed = true;
    try {
      await cancel();
    } finally {
      await _cloud.dispose();
      await _systemTranscripts.close();
    }
  }
}
