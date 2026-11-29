import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'tencent_asr_service.dart';

class VoiceRecognitionService {
  VoiceRecognitionService({TencentAsrService? cloud})
      : _cloud = cloud ?? TencentAsrService();

  static const _system = MethodChannel('intellectual_breed/speech_recognition');
  final TencentAsrService _cloud;
  bool _usingSystem = false;
  bool _disposed = false;

  Stream<String> get cloudTranscripts => _cloud.transcripts;

  Future<void> start() async {
    try {
      await _cloud.start();
    } on TencentAsrAuthorizationException {
      if (_disposed) return;
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) rethrow;
      await _invokeSystem<void>('start');
      _usingSystem = true;
      if (_disposed) await cancel();
    }
  }

  Future<String> stop() async {
    if (!_usingSystem) return _cloud.stop();
    try {
      return (await _invokeSystem<String>('stop').timeout(
            const Duration(seconds: 4),
            onTimeout: () => throw const TencentAsrException('获取语音识别结果超时，请重试'),
          ))
              ?.trim() ??
          '';
    } finally {
      await cancel();
    }
  }

  Future<Value?> _invokeSystem<Value>(String method) async {
    try {
      return await _system.invokeMethod<Value>(method);
    } on PlatformException catch (error) {
      throw TencentAsrException(error.message ?? '系统语音识别失败，请稍后重试');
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
    await _invokeSystem<void>('cancel');
  }

  Future<void> dispose() async {
    _disposed = true;
    try {
      await cancel();
    } finally {
      await _cloud.dispose();
    }
  }
}
