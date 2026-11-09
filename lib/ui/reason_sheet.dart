import 'package:flutter/material.dart';

import '../models/distraction_reason.dart';
import 'reason_style.dart';

/// 이탈 사유를 고르는 아래쪽 시트. 고르지 않고 닫으면 null.
///
/// 타이머 화면(복귀 직후·사유 변경)과 기록 상세 화면이 함께 쓴다.
Future<DistractionReason?> showReasonSheet(
  BuildContext context, {
  required String title,
  String? hint,
}) {
  return showModalBottomSheet<DistractionReason>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                  child: Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              for (final reason in DistractionReason.choices)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: ReasonBadge(reason: reason, size: 38),
                  title: Text(
                    reason.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: reason.category == ReasonCategory.excluded
                      ? const Text('이탈 횟수에서는 빼요')
                      : null,
                  onTap: () => Navigator.pop(sheetContext, reason),
                ),
            ],
          ),
        ),
      );
    },
  );
}
