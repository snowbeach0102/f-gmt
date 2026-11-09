import 'package:flutter/material.dart';

import '../data/study_store.dart';
import '../models/app_settings.dart';
import '../models/subject.dart';
import 'app_theme.dart';
import 'goal_picker.dart';
import 'subject_picker.dart';
import 'subject_style.dart';

/// 각 화면 앱바 오른쪽에 두는 설정 버튼. 설정은 탭이 아니라 여기서만 연다.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, required this.store});

  final StudyStore store;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: '설정',
      icon: const Icon(Icons.settings_outlined),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SettingsPage(store: store)),
      ),
    );
  }
}

const _pomodoroFocusChoices = [15, 25, 40, 50];
const _pomodoroRestChoices = [5, 10, 15];
const _maxBreakChoices = [5, 10, 15, 30];

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store});

  final StudyStore store;

  void _update(AppSettings Function(AppSettings current) change) =>
      store.updateSettings(change(store.settings));

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String content,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _renameSubject(BuildContext context, Subject subject) async {
    final name = await showSubjectNameDialog(
      context,
      title: '과목 이름 바꾸기',
      initial: subject.name,
      takenNames: [
        for (final s in store.subjects)
          if (s.id != subject.id) s.name,
      ],
    );
    if (name != null) store.renameSubject(subject.id, name);
  }

  Future<void> _deleteSubject(BuildContext context, Subject subject) async {
    final ok = await _confirm(
      context,
      title: "'${subject.name}' 과목을 지울까요?",
      content: '이미 쌓인 기록에는 과목 이름이 그대로 남아요.',
      action: '지우기',
    );
    if (ok) store.deleteSubject(subject.id);
  }

  Future<void> _addSubject(BuildContext context) async {
    final name = await showSubjectNameDialog(
      context,
      title: '과목 추가',
      takenNames: [for (final s in store.subjects) s.name],
    );
    if (name != null) store.addSubject(name);
  }

  Future<void> _clearAll(BuildContext context) async {
    final ok = await _confirm(
      context,
      title: '기록을 모두 지울까요?',
      content:
          '공부 기록 ${store.records.length}개, 질문 메모 ${store.memos.length}개, '
          '과목 ${store.subjects.length}개가 지워져요. 되돌릴 수 없어요.',
      action: '모두 지우기',
    );
    if (!ok) return;
    store.clearData();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('기록을 모두 지웠어요.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) {
                final settings = store.settings;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    _Section(
                      title: '기본 목표 시간',
                      caption: '앱을 열 때 미리 골라 둬요. 시작 전에 바꿀 수 있어요.',
                      child: GoalPicker(
                        goal: settings.defaultGoalMinutes == null
                            ? null
                            : Duration(minutes: settings.defaultGoalMinutes!),
                        enabled: true,
                        onChanged: (goal) => _update(
                          (s) => goal == null
                              ? s.copyWith(clearDefaultGoal: true)
                              : s.copyWith(defaultGoalMinutes: goal.inMinutes),
                        ),
                      ),
                    ),
                    _Section(
                      title: '포모도로',
                      caption: '켜 두면 집중과 휴식이 자동으로 번갈아 와요.',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('포모도로 반복'),
                            value: settings.pomodoroEnabled,
                            onChanged: (on) =>
                                _update((s) => s.copyWith(pomodoroEnabled: on)),
                          ),
                          if (settings.pomodoroEnabled) ...[
                            const SizedBox(height: 4),
                            const _Label('집중 시간'),
                            _MinuteChips(
                              choices: _pomodoroFocusChoices,
                              selected: settings.pomodoroFocusMinutes,
                              onSelected: (m) => _update(
                                (s) => s.copyWith(pomodoroFocusMinutes: m),
                              ),
                            ),
                            const SizedBox(height: 12),
                            const _Label('휴식 시간'),
                            _MinuteChips(
                              choices: _pomodoroRestChoices,
                              selected: settings.pomodoroRestMinutes,
                              onSelected: (m) => _update(
                                (s) => s.copyWith(pomodoroRestMinutes: m),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    _Section(
                      title: '휴식 최대 시간',
                      caption: '직접 시작한 휴식이 이 시간을 넘으면 자동으로 끝내요.',
                      child: _MinuteChips(
                        choices: _maxBreakChoices,
                        selected: settings.maxBreakMinutes,
                        noneLabel: '제한 없음',
                        onSelected: (m) => _update(
                          (s) => m == null
                              ? s.copyWith(clearMaxBreak: true)
                              : s.copyWith(maxBreakMinutes: m),
                        ),
                      ),
                    ),
                    _Section(
                      title: '화면 모양',
                      child: SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('폰 설정'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('밝게'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('어둡게'),
                            ),
                          ],
                          selected: {settings.themeMode},
                          onSelectionChanged: (modes) => _update(
                            (s) => s.copyWith(themeMode: modes.single),
                          ),
                        ),
                      ),
                    ),
                    _Section(
                      title: '과목',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (store.subjects.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                '아직 과목이 없어요. 타이머 화면에서도 추가할 수 있어요.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ),
                          for (final subject in store.subjects)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: SubjectDot(
                                color: subjectColor(
                                  context,
                                  subject.colorIndex,
                                ),
                                size: 14,
                              ),
                              title: Text(subject.name),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: '${subject.name} 이름 바꾸기',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () =>
                                        _renameSubject(context, subject),
                                  ),
                                  IconButton(
                                    tooltip: '${subject.name} 지우기',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () =>
                                        _deleteSubject(context, subject),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 4),
                          OutlinedButton.icon(
                            onPressed: () => _addSubject(context),
                            icon: const Icon(Icons.add),
                            label: const Text('과목 추가'),
                          ),
                        ],
                      ),
                    ),
                    _Section(
                      title: '데이터',
                      caption: '기록은 이 폰 안에만 저장돼요.',
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.of(context).away,
                          ),
                          onPressed: () => _clearAll(context),
                          icon: const Icon(Icons.delete_sweep_outlined),
                          label: const Text('기록 모두 지우기'),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.caption});

  final String title;
  final String? caption;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (caption != null) ...[
                const SizedBox(height: 2),
                Text(
                  caption!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 분 단위 숫자를 칩으로 고른다. [noneLabel]이 있으면 "없음" 칩이 맨 앞에 붙는다.
class _MinuteChips extends StatelessWidget {
  const _MinuteChips({
    required this.choices,
    required this.selected,
    required this.onSelected,
    this.noneLabel,
  });

  final List<int> choices;
  final int? selected;
  final String? noneLabel;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    Widget chip(String label, bool isSelected, VoidCallback onTap) {
      return ChoiceChip(
        label: Text(label),
        selected: isSelected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        backgroundColor: colors.card,
        selectedColor: colors.focusSoft,
        side: BorderSide(color: isSelected ? colors.focus : colors.border),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: isSelected
              ? colors.focus
              : Theme.of(context).colorScheme.onSurface,
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        if (noneLabel != null)
          chip(noneLabel!, selected == null, () => onSelected(null)),
        for (final minutes in choices)
          chip('$minutes분', selected == minutes, () => onSelected(minutes)),
      ],
    );
  }
}
