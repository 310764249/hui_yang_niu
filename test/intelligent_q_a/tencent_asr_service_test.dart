import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/services/tencent_asr_service.dart';
import 'package:record/record.dart';

class _Authorization extends TencentAsrAuthorizationProvider {
  _Authorization(this.uri);

  final Uri uri;

  @override
  Future<Uri> createWebSocketUri(String voiceId) async => uri;
}

class _Recorder extends Fake implements AudioRecorder {
  final audio = StreamController<Uint8List>();

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async =>
      audio.stream;

  @override
  Future<String?> stop() async {
    Timer.run(() {
      audio.add(Uint8List.fromList([3, 4]));
      unawaited(audio.close());
    });
    return null;
  }

  @override
  Future<void> cancel() async => unawaited(audio.close());

  @override
  Future<void> dispose() async => unawaited(audio.close());
}

void main() {
  test(
    'cloud ASR drains recorder audio before sending the end marker',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final frames = <Object>[];
      server.transform(WebSocketTransformer()).listen((socket) {
        socket.add('{"code":0}');
        socket.listen((frame) {
          frames.add(frame);
          if (frame is String) {
            socket.add(
              '{"code":0,"result":{"index":0,"voice_text_str":"识别完整"}}',
            );
            socket.add(
              '{"code":0,"final":1,"result":{"index":0,"voice_text_str":""}}',
            );
          }
        });
      });
      final recorder = _Recorder();
      final service = TencentAsrService(
        authorizationProvider: _Authorization(
          Uri.parse('ws://127.0.0.1:${server.port}'),
        ),
        recorder: recorder,
      );
      addTearDown(service.dispose);

      await service.start();
      recorder.audio.add(Uint8List.fromList([1, 2]));
      expect(await service.stop(), '识别完整');
      expect(frames, [
        [1, 2, 3, 4],
        '{"type":"end"}',
      ]);
    },
  );

  test(
    'cloud disconnect preserves text received before the final result',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.transform(WebSocketTransformer()).listen((socket) {
        socket.add('{"code":0}');
        socket.listen((frame) async {
          if (frame is List<int>) {
            socket.add(
              '{"code":0,"result":{"index":0,"voice_text_str":"已收到的语音"}}',
            );
            await socket.close();
          }
        });
      });
      final recorder = _Recorder();
      final service = TencentAsrService(
        authorizationProvider: _Authorization(
          Uri.parse('ws://127.0.0.1:${server.port}'),
        ),
        recorder: recorder,
      );
      addTearDown(service.dispose);

      final events = expectLater(
        service.transcripts,
        emitsInOrder([
          '已收到的语音',
          emitsError(
            isA<TencentAsrInterruptedException>().having(
              (error) => error.transcript,
              'transcript',
              '已收到的语音',
            ),
          ),
        ]),
      );
      await service.start();
      recorder.audio.add(Uint8List(6400));
      await events;
      await service.cancel();
    },
  );

  test('Tencent ASR signer creates a short-lived signed websocket URL', () {
    final uri = TencentAsrSigner.buildWebSocketUri(
      credentials: const TencentAsrCredentials(
        appId: '123456',
        secretId: 'test-secret-id',
        secretKey: 'test-secret-key',
        token: 'temporary-token',
      ),
      voiceId: 'voice-1',
      now: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      nonce: 42,
    );

    expect(uri.scheme, 'wss');
    expect(uri.host, 'asr.cloud.tencent.com');
    expect(uri.path, '/asr/v2/123456');
    expect(uri.queryParameters['timestamp'], '1700000000');
    expect(uri.queryParameters['expired'], '1700000300');
    expect(uri.queryParameters['voice_format'], '1');
    expect(uri.queryParameters['token'], 'temporary-token');

    final unsigned = SplayTreeMap<String, String>.from(uri.queryParameters)
      ..remove('signature');
    final canonicalQuery = unsigned.entries
        .map((entry) => '${entry.key}=${Uri.encodeQueryComponent(entry.value)}')
        .join('&');
    final canonical = 'asr.cloud.tencent.com/asr/v2/123456?$canonicalQuery';
    final expected = base64Encode(
      Hmac(
        sha1,
        utf8.encode('test-secret-key'),
      ).convert(utf8.encode(canonical)).bytes,
    );
    expect(uri.queryParameters['signature'], expected);
  });

  test('Tencent ASR signer rejects incomplete credentials', () {
    expect(
      () => TencentAsrSigner.buildWebSocketUri(
        credentials: const TencentAsrCredentials(
          appId: '',
          secretId: '',
          secretKey: '',
        ),
        voiceId: 'voice-1',
      ),
      throwsA(isA<TencentAsrException>()),
    );
  });
}
