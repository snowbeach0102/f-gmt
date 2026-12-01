import 'package:flutter/material.dart';

import '../models/distraction_reason.dart';
import 'app_theme.dart';

/// 이탈 사유마다 쓰는 아이콘. 문구와 분류는 모델에서, 모양은 여기서 정한다.
IconData reasonIcon(DistractionReason reason) {
  return switch (reason) {
    DistractionReason.shortForm => Icons.smart_display_outlined,
    DistractionReason.messenger => Icons.chat_bubble_outline,
    DistractionReason.stuck => Icons.help_outline,
    DistractionReason.otherDistraction => Icons.more_horiz,
    DistractionReason.studyApp => Icons.menu_book_outlined,
    DistractionReason.screenOffOrCall => Icons.phone_outlined,
    DistractionReason.unselected => Icons.remove,
  };
}

/// 분류별 색: 확정 이탈은 붉은 갈색, 제외는 회색, 아직 정하지 않은 것은 호박색.
({Color fg, Color bg}) reasonTone(AppColors colors, ReasonCategory category) {
  return switch (category) {
    ReasonCategory.confirmed => (fg: colors.away, bg: colors.awaySoft),
    ReasonCategory.excluded => (fg: colors.neutral, bg: colors.neutralSoft),
    ReasonCategory.undecided => (fg: colors.rest, bg: colors.restSoft),
  };
}

/// 사유를 나타내는 둥근 아이콘 배지.
class ReasonBadge extends StatelessWidget {
  const ReasonBadge({super.key, required this.reason, this.size = 40});

  final DistractionReason reason;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = reasonTone(AppColors.of(context), reason.category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone.bg, shape: BoxShape.circle),
      child: Icon(reasonIcon(reason), size: size * 0.5, color: tone.fg),
    );
  }
}
