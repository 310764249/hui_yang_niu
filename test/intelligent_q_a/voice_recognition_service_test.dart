import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/services/tencent_asr_service.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/services/voice_recognition_service.dart';

class FakeCloudRecognition implements TencentAsrService {
  FakeCloudRecognition(this.startError);

  final TencentAsrException startError;

  @override
  Future<void> start() async => throw startError;

  @override
  Future<void> cancel() async {}

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Android uses system recognition if cloud authorization fails',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    const channel = MethodChannel('intellectual_breed/speech_recognition');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'stop' ? '牛只如何补充营养' : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final service = VoiceRecognitionService(
      cloud: FakeCloudRecognition(const TencentAsrAuthorizationException()),
    );
    addTearDown(service.dispose);
    await service.start();
    expect(await service.stop(), '牛只如何补充营养');
    expect(calls, ['start', 'stop', 'cancel']);
  });

  test('microphone permission errors reach the input without starting fallback',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    const permission = TencentAsrException('请允许使用麦克风后再试');
    final service =
        VoiceRecognitionService(cloud: FakeCloudRecognition(permission));
    addTearDown(service.dispose);
    await expectLater(service.start(), throwsA(same(permission)));
  });
}
