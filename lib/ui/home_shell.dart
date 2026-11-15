import 'package:flutter/material.dart';

import '../data/study_store.dart';
import '../nudge/nudge_scheduler.dart';
import '../platform/screen_events.dart';
import '../session/focus_session.dart';
import 'app_theme.dart';
import 'focus_timer_page.dart';
import 'records_page.dart';
import 'stats_page.dart';

/// 앱의 뼈대: 아래 탭 세 개(타이머 · 기록 · 통계).
///
/// 탭을 옮겨도 각 화면의 상태(진행 중인 세션 포함)가 남도록 `IndexedStack`에 둔다.
/// 설정은 탭이 아니라 각 화면 앱바의 톱니바퀴로 연다.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.store,
    this.session,
    this.now,
    this.screenEvents,
    this.nudge,
  });

  final StudyStore store;

  /// 이탈이 길어질 때 질문 알림을 보내는 규칙. 앱 시작 때(`main.dart`) 넣고, 테스트에서는 생략한다.
  final NudgeScheduler? nudge;

  /// 화면 꺼짐·켜짐·잠금 해제 신호. 앱 시작 때(`main.dart`) 넣고, 테스트에서는 생략한다.
  final Stream<ScreenEvent>? screenEvents;

  /// 테스트에서 가짜 시계를 쓰는 세션을 넣기 위한 주입 지점.
  final FocusSession? session;

  /// 통계가 "오늘"로 삼을 시각. 테스트에서 고정할 때만 넣는다.
  final DateTime Function()? now;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // 바깥에 Scaffold 를 또 두면 스낵바가 겹쳐 보여서, 안쪽 화면의 Scaffold 만 쓰고
    // 탭 막대는 그 아래에 직접 붙인다.
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          Expanded(
            // 탭 막대가 아래 여백(제스처 막대)을 처리하므로 화면 쪽에서는 빼 준다.
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: IndexedStack(
                index: _index,
                children: [
                  FocusTimerPage(
                    store: widget.store,
                    session: widget.session,
                    screenEvents: widget.screenEvents,
                    nudge: widget.nudge,
                  ),
                  RecordsPage(store: widget.store, now: widget.now),
                  StatsPage(store: widget.store, now: widget.now),
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: colors.border)),
            ),
            child: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (index) => setState(() => _index = index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.timer_outlined),
                  selectedIcon: Icon(Icons.timer),
                  label: '타이머',
                ),
                NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book),
                  label: '기록',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart),
                  label: '통계',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
