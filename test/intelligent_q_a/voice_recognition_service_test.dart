import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/services/tencent_asr_service.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/services/voice_recognition_service.dart';

class FakeCloudRecognition implements TencentAsrService {
  FakeCloudRecognition(this.startError);

  final TencentAsrException startError;
  int startCount = 0;

  @override
  Stream<String> get transcripts => const Stream.empty();

  @override
  Future<void> start() async {
    startCount++;
    throw startError;
  }

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
  const system = MethodChannel('intellectual_breed/speech_recognition');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(permissions, null);
    messenger.setMockMethodCallHandler(system, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'Android uses system recognition if cloud authorization fails',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(permissions, (_) async => 1);
      final calls = <String>[];
      messenger.setMockMethodCallHandler(system, (call) async {
        calls.add(call.method);
        return call.method == 'stop' ? '牛只如何补充营养' : null;
      });
      final service = VoiceRecognitionService(
        cloud: FakeCloudRecognition(const TencentAsrAuthorizationException()),
      );
      addTearDown(service.dispose);
      await service.start();
      expect(await service.stop(), '牛只如何补充营养');
      expect(calls, ['start', 'stop', 'cancel']);
    },
  );

  test(
    'Android delivers the transcript when system recognition ends early',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(permissions, (_) async => 1);
      messenger.setMockMethodCallHandler(system, (_) async => null);
      final service = VoiceRecognitionService(
        cloud: FakeCloudRecognition(const TencentAsrAuthorizationException()),
      );
      addTearDown(service.dispose);
      await service.start();
      final result = expectLater(
        service.transcripts,
        emitsError(
          isA<TencentAsrInterruptedException>().having(
            (error) => error.transcript,
            'transcript',
            '已识别语音',
          ),
        ),
      );
      const codec = StandardMethodCodec();
      await messenger.handlePlatformMessage(
        system.name,
        codec.encodeMethodCall(
          const MethodCall('interrupted', {
            'message': '系统语音识别提前结束',
            'transcript': '已识别语音',
          }),
        ),
        (_) {},
      );
      await result;
    },
  );

  test(
    'missing microphone permission does not request or start recognition',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(permissions, (call) async {
        calls.add(call.method);
        return 0;
      });
      final cloud = FakeCloudRecognition(
        const TencentAsrAuthorizationException(),
      );
      final service = VoiceRecognitionService(cloud: cloud);
      addTearDown(service.dispose);
      await expectLater(
        service.start(),
        throwsA(isA<MicrophonePermissionException>()),
      );
      expect(calls, ['checkPermissionStatus']);
      expect(cloud.startCount, 0);
    },
  );

  test('permanently denied microphone access points to settings', () async {
    messenger.setMockMethodCallHandler(permissions, (call) async {
      expect(call.method, 'requestPermissions');
      final groups = call.arguments as List;
      return {groups.single: 4};
    });
    final cloud = FakeCloudRecognition(
      const TencentAsrAuthorizationException(),
    );
    final service = VoiceRecognitionService(cloud: cloud);
    addTearDown(service.dispose);
    await expectLater(
      service.requestMicrophonePermission(),
      throwsA(
        isA<MicrophonePermissionException>().having(
          (error) => error.message,
          'message',
          contains('系统设置'),
        ),
      ),
    );
    expect(cloud.startCount, 0);
  });

  test(
    'disposing cancels Android recognition while it is still starting',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(permissions, (_) async => 1);
      final systemStarting = Completer<void>();
      final startReply = Completer<void>();
      messenger.setMockMethodCallHandler(system, (call) async {
        if (call.method == 'start') {
          systemStarting.complete();
          await startReply.future;
          throw PlatformException(code: 'cancelled');
        }
        expect(call.method, 'cancel');
        startReply.complete();
        return null;
      });
      final service = VoiceRecognitionService(
        cloud: FakeCloudRecognition(const TencentAsrAuthorizationException()),
      );

      final start = expectLater(
        service.start(),
        throwsA(isA<TencentAsrException>()),
      );
      await systemStarting.future;
      await service.dispose();
      await start;
    },
  );
}
