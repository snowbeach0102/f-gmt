import 'package:flutter/material.dart';

import '../models/subject.dart';
import 'app_theme.dart';
import 'subject_style.dart';

/// 공부 시작 전에 과목을 고르는 칩 줄. 고른 칩을 다시 누르면 선택이 풀리고, 맨 끝에서 새 과목을 만든다.
class SubjectPicker extends StatelessWidget {
  const SubjectPicker({
    super.key,
    required this.subjects,
    required this.selectedId,
    required this.enabled,
    required this.onSelected,
    required this.onAdd,
  });

  final List<Subject> subjects;
  final String? selectedId;
  final bool enabled;
  final ValueChanged<Subject?> onSelected;

  /// 새 과목 이름이 정해졌을 때. 이미 있는 이름인지는 [showSubjectNameDialog]가 먼저 걸러 준다.
  final ValueChanged<String> onAdd;

  Future<void> _add(BuildContext context) async {
    final name = await showSubjectNameDialog(
      context,
      title: '과목 추가',
      takenNames: [for (final s in subjects) s.name],
    );
    if (name != null) onAdd(name);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    return Column(
      children: [
        Text(
          '공부할 과목',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final subject in subjects)
              _chip(context, subject, colors, onSurface),
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('과목 추가'),
              onPressed: enabled ? () => _add(context) : null,
              backgroundColor: colors.card,
              side: BorderSide(color: colors.border),
              shape: const StadiumBorder(),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: enabled ? onSurface : onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _chip(
    BuildContext context,
    Subject subject,
    AppColors colors,
    Color onSurface,
  ) {
    final color = subjectColor(context, subject.colorIndex);
    final selected = subject.id == selectedId;
    return ChoiceChip(
      avatar: SubjectDot(color: color),
      label: Text(subject.name),
      selected: selected,
      showCheckmark: false,
      onSelected: enabled
          ? (value) => onSelected(value ? subject : null)
          : null,
      backgroundColor: colors.card,
      selectedColor: color.withValues(alpha: 0.16),
      // 진행 중에는 바꿀 수 없지만, 고른 과목은 그대로 보여 준다.
      disabledColor: selected ? color.withValues(alpha: 0.16) : colors.card,
      side: BorderSide(color: selected ? color : colors.border),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        color: selected
            ? color
            : (enabled ? onSurface : onSurface.withValues(alpha: 0.55)),
      ),
    );
  }
}

/// 과목 이름을 입력받는 창. 비었거나 [takenNames]와 겹치면 닫지 않고 이유를 알려 준다.
/// 겹침은 대소문자를 가리지 않는다. 취소하면 null.
Future<String?> showSubjectNameDialog(
  BuildContext context, {
  required String title,
  String? initial,
  List<String> takenNames = const [],
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _SubjectNameDialog(
      title: title,
      initial: initial,
      takenNames: takenNames,
    ),
  );
}

class _SubjectNameDialog extends StatefulWidget {
  const _SubjectNameDialog({
    required this.title,
    required this.initial,
    required this.takenNames,
  });

  final String title;
  final String? initial;
  final List<String> takenNames;

  @override
  State<_SubjectNameDialog> createState() => _SubjectNameDialogState();
}

class _SubjectNameDialogState extends State<_SubjectNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '과목 이름을 적어 주세요');
      return;
    }
    final taken = widget.takenNames.any(
      (other) => other.toLowerCase() == name.toLowerCase(),
    );
    if (taken) {
      setState(() => _error = '이미 있는 과목이에요');
      return;
    }
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 12,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: '예: 수학, 영어, 코딩',
          errorText: _error,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(onPressed: _submit, child: const Text('확인')),
      ],
    );
  }
}
