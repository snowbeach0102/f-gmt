import 'package:flutter/material.dart';

import '../session/session_summary.dart';
import 'summary_body.dart';

/// 세션이 끝난 직후와 "세션 요약 보기"에서 띄우는 요약 창.
Future<void> showSessionSummary(
  BuildContext context, {
  required SessionSummary summary,
  required Duration focusTime,
  Duration breakTotal = Duration.zero,
  Duration? goal,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      title: const Text('세션 요약'),
      content: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SessionSummaryBody(
            summary: summary,
            focusTime: focusTime,
            breakTotal: breakTotal,
            goal: goal,
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      actions: [
        Builder(
          builder: (context) => FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 46)),
            onPressed: () => Navigator.pop(context),
            child: const Text('닫기'),
          ),
        ),
      ],
    ),
  );
}
