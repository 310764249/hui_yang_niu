import 'package:flutter/widgets.dart';

class AiEventBadge extends StatelessWidget {
  const AiEventBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsetsDirectional.only(start: 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(4),
      ),
      child: const Text(
        'AI',
        semanticsLabel: 'AI 添加',
        style: TextStyle(
          color: Color(0xFFB85000),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
