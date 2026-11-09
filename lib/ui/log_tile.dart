import 'package:flutter/material.dart';

import '../core/format.dart';
import '../models/distraction_log.dart';
import 'app_theme.dart';
import 'reason_style.dart';

/// 이탈 기록 한 건. 눌러서 사유를 바꾸고, [onDelete]가 있으면 삭제 버튼도 보인다.
class DistractionLogTile extends StatelessWidget {
  const DistractionLogTile({
    super.key,
    required this.log,
    required this.onEdit,
    this.onDelete,
  });

  final DistractionLog log;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.border),
        ),
        child: ListTile(
          contentPadding: EdgeInsets.fromLTRB(
            14,
            4,
            onDelete == null ? 14 : 6,
            4,
          ),
          leading: ReasonBadge(reason: log.reason),
          // 알림 목록처럼 이유를 먼저, 나간 시각과 시간을 아래에 둔다.
          title: Text(
            log.reason.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${formatTimeOfDay(log.leftAt)} 이탈 · '
            '${formatAway(log.duration ?? Duration.zero)}',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          onTap: onEdit,
          trailing: onDelete == null
              ? null
              : IconButton(
                  tooltip: '삭제',
                  icon: const Icon(Icons.delete_outline),
                  color: theme.colorScheme.onSurfaceVariant,
                  onPressed: onDelete,
                ),
        ),
      ),
    );
  }
}
