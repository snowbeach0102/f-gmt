import 'dart:async';

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// 복귀 미션을 마친 방식.
enum MissionResult {
  /// 이번에 할 일을 따라 쓰고 돌아왔다.
  done,

  /// 건너뛰었다.
  skipped,
}

/// 앱을 오래 떠나 있던 사용자가 "아, 다시 공부해야지" 하고 의식적으로 돌아오게 하는 화면.
///
/// 시작할 때 적어 둔 "이번에 할 일"을 직접 따라 쓰면 닫힌다. 띄어쓰기와 대소문자는 무시한다.
/// 곧바로 건너뛰지 못하도록 [skipAfter] 뒤에야 건너뛰기 버튼이 나타나며, 건너뛰어도 벌점은 없다.
class MissionPage extends StatefulWidget {
  const MissionPage({
    super.key,
    required this.goalText,
    this.skipAfter = const Duration(seconds: 10),
  });

  /// 따라 쓸 문장(이번에 할 일).
  final String goalText;

  /// 이 시간이 지나야 건너뛰기 버튼이 나타난다.
  final Duration skipAfter;

  /// 띄어쓰기와 대소문자를 무시하고 비교하려고 문장을 같은 꼴로 만든다.
  static String normalize(String text) =>
      text.replaceAll(RegExp(r'\s+'), '').toLowerCase();

  /// [typed] 가 [goal] 과 같은 문장으로 인정되는지.
  static bool matches(String goal, String typed) {
    final target = normalize(goal);
    return target.isNotEmpty && normalize(typed) == target;
  }

  @override
  State<MissionPage> createState() => _MissionPageState();
}

class _MissionPageState extends State<MissionPage> with WidgetsBindingObserver {
  /// 앱이 앞으로 온 뒤 키보드를 부르기까지 기다리는 시간.
  static const Duration _keyboardDelay = Duration(milliseconds: 300);

  final TextEditingController _controller = TextEditingController();
  final FocusNode _fieldFocus = FocusNode();
  Timer? _skipTimer;
  Timer? _keyboardTimer;
  bool _canSkip = false;

  bool get _matched => MissionPage.matches(widget.goalText, _controller.text);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _skipTimer = Timer(widget.skipAfter, () {
      if (mounted) setState(() => _canSkip = true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 이 화면은 앱이 화면 밖에 있을 때 띄워진다. 폰 로그로 보면 자동 초점은 창이 초점을 받기
    // 전에 키보드를 불러 안드로이드가 무시하고, 창이 초점을 받는 순간에는 안드로이드가 키보드를
    // 숨긴다. 그래서 완전히 앞으로 온 뒤 잠시 있다가 다시 부른다.
    if (state != AppLifecycleState.resumed) return;
    _keyboardTimer?.cancel();
    _keyboardTimer = Timer(_keyboardDelay, _showKeyboard);
  }

  void _showKeyboard() {
    // 위에 다른 창(사유 시트 등)이 있으면 그 창을 건드리지 않는다.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _fieldFocus.context
        ?.findAncestorStateOfType<EditableTextState>()
        ?.requestKeyboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keyboardTimer?.cancel();
    _skipTimer?.cancel();
    _controller.dispose();
    _fieldFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    // 사용자가 직접 쓰거나 건너뛰어야 닫힌다. 뒤로 가기로는 닫히지 않는다.
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                children: [
                  Icon(Icons.flag_rounded, size: 40, color: colors.focus),
                  const SizedBox(height: 16),
                  Text(
                    '잠깐, 돌아올 시간이에요',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '이번에 하려던 일을 직접 한 번 적어 볼까요?',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        widget.goalText,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _controller,
                    focusNode: _fieldFocus,
                    autofocus: true,
                    maxLines: 1,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) {
                      if (_matched) Navigator.pop(context, MissionResult.done);
                    },
                    decoration: InputDecoration(
                      labelText: '위 문장을 따라 써 보세요',
                      prefixIcon: const Icon(Icons.edit_outlined),
                      suffixIcon: _matched
                          ? Icon(Icons.check_circle, color: colors.focus)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52),
                    ),
                    onPressed: _matched
                        ? () => Navigator.pop(context, MissionResult.done)
                        : null,
                    child: const Text('돌아왔어요'),
                  ),
                  if (_canSkip) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () =>
                          Navigator.pop(context, MissionResult.skipped),
                      child: const Text('지금은 건너뛸게요'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
