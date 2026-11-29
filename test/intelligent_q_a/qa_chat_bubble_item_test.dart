import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intellectual_breed/app/modules/intelligent_q_a/view/qa_chat_bubble_item.dart';

void main() {
  testWidgets('only the sender bubble omits extra Markdown spacing', (
    tester,
  ) async {
    const content = 'A chat message that wraps onto multiple lines.';

    Future<double> verticalInset(bool isSender) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 200,
              child: ChatBubble(content: content, isSender: isSender),
            ),
          ),
        ),
      );

      final bubble = find.byWidgetPredicate(
        (widget) => widget is Container && widget.decoration is BoxDecoration,
      );
      final text = find.text(content, findRichText: true);
      expect(tester.getSize(text).height, greaterThan(24));
      return (tester.getSize(bubble).height - tester.getSize(text).height) / 2;
    }

    expect(await verticalInset(true), 6);
    expect(await verticalInset(false), 21);
  });
}
