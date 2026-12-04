import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/backup.dart';
import '../data/server_scope.dart';
import '../data/study_store.dart';
import '../models/app_settings.dart';
import '../models/nudge_level.dart';
import '../models/subject.dart';
import '../nudge/nudge_platform.dart';
import '../nudge/nudge_scope.dart';
import '../platform/backup_platform.dart';
import '../platform/backup_scope.dart';
import 'app_theme.dart';
import 'goal_picker.dart';
import 'server_records_page.dart';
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

  /// 알림 강도를 바꾼다. "알림+미션"을 고르는데 권한이 없으면 왜 필요한지 설명하고 설정으로 안내한다.
  /// 허용하지 않아도 강도는 저장되고, 그동안은 알림만 보낸다(앱이 알아서 알림으로 대신한다).
  Future<void> _setNudgeLevel(BuildContext context, NudgeLevel level) async {
    _update((s) => s.copyWith(nudgeLevel: level));
    if (level != NudgeLevel.notifyMission) return;
    final platform = NudgeScope.maybeOf(context);
    if (platform == null || await platform.hasOverlayPermission()) return;
    if (!context.mounted) return;
    final open = await _confirm(
      context,
      title: "'다른 앱 위에 표시' 권한이 필요해요",
      content:
          '다른 앱을 보고 있을 때 이 앱을 앞으로 가져와서 이번에 할 일을 적게 하려면 '
          '이 권한이 있어야 해요. 설정에서 이 앱을 허용해 주세요.\n\n'
          '허용하지 않으면 알림만 보내요.',
      action: '설정 열기',
    );
    if (open) await platform.openOverlaySettings();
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

  /// "기록 3개, 질문 메모 2개"처럼 0개가 아닌 것만 이어서 적는다.
  static String _countsText({
    int records = 0,
    int subjects = 0,
    int memos = 0,
  }) {
    final parts = [
      if (records > 0) '기록 $records개',
      if (subjects > 0) '과목 $subjects개',
      if (memos > 0) '질문 메모 $memos개',
    ];
    return parts.join(', ');
  }

  static String _dateTimeText(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  /// 기록·과목·질문 메모를 파일로 저장한다. 저장 위치는 사용자가 폰의 파일 창에서 고른다.
  Future<void> _exportBackup(
    BuildContext context,
    BackupPlatform backup,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

    if (store.records.isEmpty &&
        store.subjects.isEmpty &&
        store.memos.isEmpty) {
      say('내보낼 기록이 아직 없어요.');
      return;
    }
    final now = DateTime.now();
    final bytes = Uint8List.fromList(utf8.encode(store.exportBackup(now: now)));
    try {
      final saved = await backup.saveFile(
        fileName: backupFileName(now),
        bytes: bytes,
      );
      if (!saved) return;
    } catch (_) {
      say('백업 파일을 저장하지 못했어요. 저장 공간을 확인하고 다시 해 보세요.');
      return;
    }
    say(
      '백업 파일을 저장했어요. ${_countsText(records: store.records.length, subjects: store.subjects.length, memos: store.memos.length)}가 들어 있어요.',
    );
  }

  /// 백업 파일을 골라 이 폰에 없는 것만 더한다. 더하기 전에 무엇이 더해지는지 보여 주고 묻는다.
  Future<void> _importBackup(
    BuildContext context,
    BackupPlatform backup,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

    final BackupContents contents;
    try {
      final bytes = await backup.pickFile();
      if (bytes == null) return;
      contents = parseBackupBytes(bytes);
    } on BackupFormatException catch (e) {
      say(e.message);
      return;
    } catch (_) {
      say('파일을 읽지 못했어요. 다시 해 보세요.');
      return;
    }

    final preview = store.previewMerge(contents);
    if (preview.nothingNew) {
      say(
        contents.isEmpty && contents.skipped == 0
            ? '이 백업 파일에는 기록이 없어요.'
            : '이미 이 폰에 모두 있어서 더할 게 없어요.',
      );
      return;
    }
    if (!context.mounted) return;
    final made = contents.exportedAt;
    final ok = await _confirm(
      context,
      title: '백업을 불러올까요?',
      content:
          '${_countsText(records: preview.records, subjects: preview.subjects, memos: preview.memos)}를 더해요.\n'
          '이 폰에 이미 있는 것은 그대로 둬요. 예전에 지운 기록이 파일에 있으면 다시 돌아와요.'
          '${contents.skipped > 0 ? '\n읽을 수 없는 항목 ${contents.skipped}개는 건너뛰어요.' : ''}'
          '${made != null ? '\n\n파일을 만든 때: ${_dateTimeText(made)}' : ''}',
      action: '불러오기',
    );
    if (!ok) return;
    final result = store.mergeBackup(contents);
    say(
      '${_countsText(records: result.records, subjects: result.subjects, memos: result.memos)}를 더했어요.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final backup = BackupScope.maybeOf(context);
    final server = ServerScope.maybeOf(context);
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
                      title: '이탈 알림',
                      caption:
                          '앱을 떠난 지 3분, 10분이 되면 계획에 있던 일인지 물어봐요. '
                          '"알림+미션"은 3분이 되면 앱을 앞으로 가져와 이번에 할 일을 '
                          '따라 쓰게 해요. 켜 두면 공부하는 동안 알림창에 "공부 중"이 떠 있어요.',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<NudgeLevel>(
                              showSelectedIcon: false,
                              segments: [
                                for (final level in NudgeLevel.values)
                                  ButtonSegment(
                                    value: level,
                                    label: Text(level.label),
                                  ),
                              ],
                              selected: {settings.nudgeLevel},
                              onSelectionChanged: (levels) =>
                                  _setNudgeLevel(context, levels.single),
                            ),
                          ),
                          if (settings.nudgeLevel == NudgeLevel.notifyMission)
                            const _MissionPermissionNote(),
                        ],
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
                      caption: [
                        server == null
                            ? '기록은 이 폰 안에만 저장돼요.'
                            : '새로 끝내거나 고친 공부 기록은 서버에도 보내요. '
                                  "질문 메모와 '이번에 할 일'은 보내지 않고, "
                                  '여기서 지워도 서버에는 남아요.',
                        if (backup != null)
                          '백업 파일에는 공부 기록·과목·질문 메모가 그대로 들어가니, '
                              '저장할 곳을 잘 골라 주세요.',
                      ].join(' '),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (server != null) ...[
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      ServerRecordsPage(sync: server),
                                ),
                              ),
                              icon: const Icon(Icons.cloud_outlined),
                              label: const Text('서버 기록'),
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (backup != null) ...[
                            OutlinedButton.icon(
                              onPressed: () => _exportBackup(context, backup),
                              icon: const Icon(Icons.save_alt_outlined),
                              label: const Text('백업 파일 내보내기'),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () => _importBackup(context, backup),
                              icon: const Icon(Icons.file_open_outlined),
                              label: const Text('백업 파일 불러오기'),
                            ),
                            const SizedBox(height: 8),
                          ],
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.of(context).away,
                            ),
                            onPressed: () => _clearAll(context),
                            icon: const Icon(Icons.delete_sweep_outlined),
                            label: const Text('기록 모두 지우기'),
                          ),
                        ],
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

/// "알림+미션"을 골랐을 때 '다른 앱 위에 표시' 권한이 있는지 보여 주고, 없으면 설정으로 안내한다.
/// 설정에서 허용하고 돌아오면 바로 다시 확인한다.
class _MissionPermissionNote extends StatefulWidget {
  const _MissionPermissionNote();

  @override
  State<_MissionPermissionNote> createState() => _MissionPermissionNoteState();
}

class _MissionPermissionNoteState extends State<_MissionPermissionNote>
    with WidgetsBindingObserver {
  bool? _granted;
  NudgePlatform? _platform;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _platform = NudgeScope.maybeOf(context);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final granted = await _platform?.hasOverlayPermission();
    if (mounted && granted != _granted) setState(() => _granted = granted);
  }

  @override
  Widget build(BuildContext context) {
    final platform = _platform;
    final granted = _granted;
    if (platform == null || granted == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: granted
          ? Text(
              '권한이 허용돼 있어요. 이번에 할 일을 비워 두고 시작하면 알림만 보내요.',
              style: style,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "아직 '다른 앱 위에 표시' 권한이 없어서 지금은 알림만 보내요.",
                  style: style,
                ),
                const SizedBox(height: 6),
                OutlinedButton(
                  onPressed: platform.openOverlaySettings,
                  child: const Text('권한 허용하러 가기'),
                ),
              ],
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
