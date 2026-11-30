import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/services/tencent_asr_service.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/services/voice_recognition_service.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/view/chat_input_widget.dart';

class _FakeVoiceRecognition implements VoiceRecognitionService {
  var started = Completer<void>();
  Completer<void>? permissionRequest;
  var result = Completer<String>();
  final transcriptEvents = StreamController<String>.broadcast();
  int permissionRequestCount = 0;
  int startCount = 0;
  int stopCount = 0;
  int cancelCount = 0;

  @override
  Stream<String> get transcripts => transcriptEvents.stream;

  @override
  Future<void> requestMicrophonePermission() async {
    permissionRequestCount++;
    await permissionRequest?.future;
  }

  @override
  Future<void> start() {
    startCount++;
    return started.future;
  }

  @override
  Future<String> stop() {
    stopCount++;
    return result.future;
  }

  @override
  Future<void> cancel() async => cancelCount++;

  @override
  Future<void> dispose() => transcriptEvents.close();
}

Future<void> _pumpInput(
  WidgetTester tester,
  _FakeVoiceRecognition recognition,
  ValueChanged<String> onSend, {
  String? draft,
  ValueNotifier<bool>? replying,
  bool voiceMode = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: FlutterSmartDialog.init(),
      home: Scaffold(
        bottomNavigationBar: ValueListenableBuilder<bool>(
          valueListenable: replying ?? const AlwaysStoppedAnimation(false),
          builder:
              (context, isReplying, _) => ChatInputWidget(
                onSend: onSend,
                enabled: !isReplying,
                voiceRecognitionService: recognition,
              ),
        ),
      ),
    ),
  );
  if (draft != null) await tester.enterText(find.byType(TextField), draft);
  if (voiceMode) {
    await tester.tap(find.byTooltip('语音输入'));
    await tester.pump();
  }
}

Finder _inputButton(String tooltip) => find.byWidgetPredicate(
  (widget) => widget is IconButton && widget.tooltip == tooltip,
);

final _shortRecordingHint = find.textContaining('录音时间过短');
final _noSpeechHint = find.textContaining('未识别到语音');

void main() {
  testWidgets('first permission grant waits for a fresh recording gesture', (
    tester,
  ) async {
    final recognition =
        _FakeVoiceRecognition()..permissionRequest = Completer<void>();
    final messages = <String>[];
    await _pumpInput(tester, recognition, messages.add, voiceMode: false);

    await tester.tap(find.byTooltip('语音输入'));
    await tester.pump();
    expect(recognition.permissionRequestCount, 1);
    expect(tester.widget<IconButton>(_inputButton('语音输入')).onPressed, isNull);
    expect(find.text('按住说话'), findsNothing);
    expect(find.text('正在启动录音…'), findsNothing);
    expect(recognition.startCount, 0);

    recognition.permissionRequest!.complete();
    await tester.pump();
    expect(find.text('按住说话'), findsOneWidget);
    expect(find.text('正在录音'), findsNothing);
    expect(recognition.startCount, 0);

    final press = await tester.startGesture(
      tester.getCenter(find.text('按住说话')),
    );
    await tester.pump(kLongPressTimeout);
    recognition.started.complete();
    await tester.pump();
    expect(find.text('正在录音'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await press.up();
    recognition.result.complete('查看牛只档案');
    await tester.pumpAndSettle();
    expect(messages, ['查看牛只档案']);
  });

  testWidgets(
    'releasing sends only the final transcript and keeps voice mode',
    (tester) async {
      final recognition = _FakeVoiceRecognition();
      final messages = <String>[];
      await _pumpInput(tester, recognition, messages.add, draft: '手动草稿');
      final voiceButton = find.text('按住说话');

      await tester.tap(voiceButton);
      await tester.pump(kLongPressTimeout);
      expect(recognition.startCount, 0);
      expect(find.text('正在启动录音…'), findsNothing);

      final press = await tester.startGesture(tester.getCenter(voiceButton));
      await tester.pump(kLongPressTimeout);
      expect(recognition.startCount, 1);
      expect(find.text('正在启动录音…'), findsOneWidget);

      recognition.started.complete();
      await tester.pump();
      expect(find.text('正在录音'), findsOneWidget);
      expect(find.text('松开结束'), findsOneWidget);
      recognition.transcriptEvents.add('查看牛只');
      await tester.pump();
      expect(messages, isEmpty);

      await tester.pump(const Duration(seconds: 1));
      await press.up();
      await tester.pump();
      expect(recognition.stopCount, 1);
      expect(find.text('正在录音'), findsNothing);
      expect(find.text('正在启动录音…'), findsNothing);
      expect(messages, isEmpty);

      recognition.result.complete('  查看牛只档案  ');
      await tester.pumpAndSettle();
      expect(messages, ['查看牛只档案']);
      expect(voiceButton, findsOneWidget);
      expect(find.byType(TextField), findsNothing);

      await tester.tap(find.byTooltip('键盘输入'));
      await tester.pumpAndSettle();
      expect(find.text('手动草稿'), findsOneWidget);
      await tester.tap(find.byTooltip('发送'));
      await tester.pumpAndSettle();
      expect(messages, ['查看牛只档案', '手动草稿']);
      expect(find.byType(TextField), findsOneWidget);
      expect(voiceButton, findsNothing);
    },
  );

  testWidgets('recording under one second excludes microphone startup time', (
    tester,
  ) async {
    final recognition = _FakeVoiceRecognition();
    final messages = <String>[];
    await _pumpInput(tester, recognition, messages.add);
    final press = await tester.startGesture(
      tester.getCenter(find.text('按住说话')),
    );
    await tester.pump(const Duration(seconds: 2));
    recognition.started.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 999));
    await press.up();
    await tester.pumpAndSettle();

    expect(recognition.cancelCount, 1);
    expect(recognition.stopCount, 0);
    expect(_shortRecordingHint, findsOneWidget);
    expect(_noSpeechHint, findsNothing);
    expect(messages, isEmpty);
    expect(find.text('按住说话'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'a one-second recording with no result keeps the no-speech hint',
    (tester) async {
      final recognition = _FakeVoiceRecognition();
      final messages = <String>[];
      await _pumpInput(tester, recognition, messages.add);
      final press = await tester.startGesture(
        tester.getCenter(find.text('按住说话')),
      );
      await tester.pump(kLongPressTimeout);
      recognition.started.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await press.up();
      recognition.result.complete(' ');
      await tester.pumpAndSettle();

      expect(recognition.stopCount, 1);
      expect(_noSpeechHint, findsOneWidget);
      expect(_shortRecordingHint, findsNothing);
      expect(messages, isEmpty);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    },
  );

  for (final afterRelease in [false, true]) {
    testWidgets(
      'long recording preserves partial text after interruption ($afterRelease)',
      (tester) async {
        final recognition = _FakeVoiceRecognition();
        final messages = <String>[];
        await _pumpInput(tester, recognition, messages.add, draft: '手动草稿');
        final press = await tester.startGesture(
          tester.getCenter(find.text('按住说话')),
        );
        await tester.pump(kLongPressTimeout);
        recognition.started.complete();
        await tester.pump();
        await tester.pump(const Duration(seconds: 45));
        const interruption = TencentAsrInterruptedException('连接已断开', '已识别片段');
        if (afterRelease) {
          await press.up();
          await tester.pump();
          recognition.result.completeError(interruption);
        } else {
          recognition.transcriptEvents.addError(interruption);
          await tester.pump();
          await press.up();
        }
        await tester.pumpAndSettle();

        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          '手动草稿\n已识别片段',
        );
        expect(find.text('正在录音'), findsNothing);
        expect(recognition.stopCount, afterRelease ? 1 : 0);
        expect(recognition.cancelCount, afterRelease ? 0 : 1);
        expect(messages, isEmpty);

        await tester.tap(_inputButton('发送'));
        await tester.pumpAndSettle();
        expect(messages, ['手动草稿\n已识别片段']);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets('release before microphone readiness cancels and allows retry', (
    tester,
  ) async {
    final recognition = _FakeVoiceRecognition();
    final messages = <String>[];
    await _pumpInput(tester, recognition, messages.add);
    final press = await tester.startGesture(
      tester.getCenter(find.text('按住说话')),
    );
    await tester.pump(kLongPressTimeout);
    expect(find.text('正在启动录音…'), findsOneWidget);

    await press.up();
    await tester.pump();
    expect(find.text('正在启动录音…'), findsNothing);
    expect(_shortRecordingHint, findsOneWidget);

    recognition.started.complete();
    await tester.pump();
    expect(recognition.cancelCount, 1);
    expect(recognition.stopCount, 0);
    expect(find.text('正在录音'), findsNothing);
    expect(messages, isEmpty);

    recognition.started = Completer<void>();
    final retry = await tester.startGesture(
      tester.getCenter(find.text('按住说话')),
    );
    await tester.pump(kLongPressTimeout);
    expect(recognition.startCount, 2);
    recognition.started.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await retry.up();
    recognition.result.complete('查看日粮配方');
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(messages, ['查看日粮配方']);
  });

  testWidgets('a canceled recording is discarded during startup', (
    tester,
  ) async {
    final recognition = _FakeVoiceRecognition();
    final messages = <String>[];
    await _pumpInput(tester, recognition, messages.add);
    final press = await tester.startGesture(
      tester.getCenter(find.text('按住说话')),
    );
    await tester.pump(kLongPressTimeout);
    await press.cancel();

    recognition.started.complete();
    await tester.pumpAndSettle();

    expect(recognition.cancelCount, 1);
    expect(recognition.stopCount, 0);
    expect(find.text('正在录音'), findsNothing);
    expect(messages, isEmpty);
  });

  testWidgets('keyboard closes and blocks submissions until the reply ends', (
    tester,
  ) async {
    final replying = ValueNotifier(false);
    addTearDown(replying.dispose);
    final messages = <String>[];
    await _pumpInput(
      tester,
      _FakeVoiceRecognition(),
      (message) {
        messages.add(message);
        replying.value = true;
      },
      replying: replying,
      voiceMode: false,
    );
    final textField = find.byType(TextField);
    final send = _inputButton('发送');

    await tester.enterText(textField, '第一条问题');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(send);
    await tester.pumpAndSettle();

    expect(messages, ['第一条问题']);
    expect(find.text('正在生成回答…'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(tester.widget<TextField>(textField).enabled, isFalse);
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    expect(tester.widget<IconButton>(_inputButton('语音输入')).onPressed, isNull);

    replying.value = false;
    await tester.pumpAndSettle();
    await tester.enterText(textField, '第二条问题');
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(messages, ['第一条问题', '第二条问题']);
  });

  testWidgets('voice mode blocks recording and discards a pending transcript', (
    tester,
  ) async {
    final replying = ValueNotifier(false);
    addTearDown(replying.dispose);
    final recognition = _FakeVoiceRecognition();
    final messages = <String>[];
    await _pumpInput(tester, recognition, messages.add, replying: replying);
    final press = await tester.startGesture(
      tester.getCenter(find.text('按住说话')),
    );
    await tester.pump(kLongPressTimeout);
    recognition.started.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await press.up();
    await tester.pump();
    expect(recognition.stopCount, 1);

    replying.value = true;
    await tester.pumpAndSettle();
    final waiting = find.text('正在生成回答…');
    expect(waiting, findsOneWidget);
    await tester.longPress(waiting);
    expect(recognition.startCount, 1);
    expect(tester.widget<IconButton>(_inputButton('键盘输入')).onPressed, isNull);

    replying.value = false;
    recognition.result.complete('已经失效的语音');
    await tester.pumpAndSettle();
    expect(messages, isEmpty);
    expect(find.byType(TextField), findsNothing);
    recognition.result = Completer<String>();
    final nextPress = await tester.startGesture(
      tester.getCenter(find.text('按住说话')),
    );
    await tester.pump(kLongPressTimeout);
    expect(recognition.startCount, 2);
    expect(find.text('正在录音'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await nextPress.up();
    await tester.pump();
    expect(recognition.stopCount, 2);
    recognition.result.complete('新的语音问题');
    await tester.pumpAndSettle();
    expect(messages, ['新的语音问题']);
  });

  testWidgets('locking voice input cancels a recording still in progress', (
    tester,
  ) async {
    final replying = ValueNotifier(false);
    addTearDown(replying.dispose);
    final recognition = _FakeVoiceRecognition();
    final messages = <String>[];
    await _pumpInput(tester, recognition, messages.add, replying: replying);
    final press = await tester.startGesture(
      tester.getCenter(find.text('按住说话')),
    );
    await tester.pump(kLongPressTimeout);
    recognition.started.complete();
    await tester.pump();
    expect(find.text('正在录音'), findsOneWidget);

    replying.value = true;
    await tester.pumpAndSettle();
    await press.up();
    await tester.pump();
    expect(find.text('正在录音'), findsNothing);
    expect(find.text('正在生成回答…'), findsOneWidget);
    expect(recognition.cancelCount, 1);
    expect(recognition.stopCount, 0);
    expect(messages, isEmpty);
  });
}
