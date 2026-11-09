import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _presetMinutes = [20, 25, 40, 60];
const _maxGoalMinutes = 600;

/// 목표 시간 선택 칩. 이미 고른 칩을 다시 누르면 목표가 없어진다.
class GoalPicker extends StatelessWidget {
  const GoalPicker({
    super.key,
    required this.goal,
    required this.enabled,
    required this.onChanged,
  });

  final Duration? goal;
  final bool enabled;
  final ValueChanged<Duration?> onChanged;

  bool get _isCustom =>
      goal != null && !_presetMinutes.contains(goal!.inMinutes);

  Future<void> _pickCustom(BuildContext context) async {
    final minutes = await showDialog<int>(
      context: context,
      builder: (_) => _CustomGoalDialog(initial: goal?.inMinutes),
    );
    if (minutes != null) onChanged(Duration(minutes: minutes));
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        for (final minutes in _presetMinutes)
          ChoiceChip(
            label: Text('$minutes분'),
            selected: goal == Duration(minutes: minutes),
            onSelected: enabled
                ? (selected) =>
                      onChanged(selected ? Duration(minutes: minutes) : null)
                : null,
          ),
        ChoiceChip(
          label: Text(_isCustom ? '${goal!.inMinutes}분' : '직접 입력'),
          selected: _isCustom,
          onSelected: enabled ? (_) => _pickCustom(context) : null,
        ),
      ],
    );
  }
}

class _CustomGoalDialog extends StatefulWidget {
  const _CustomGoalDialog({this.initial});

  final int? initial;

  @override
  State<_CustomGoalDialog> createState() => _CustomGoalDialogState();
}

class _CustomGoalDialogState extends State<_CustomGoalDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final minutes = int.tryParse(_controller.text);
    if (minutes == null || minutes < 1 || minutes > _maxGoalMinutes) {
      setState(() => _error = '1~$_maxGoalMinutes분 사이로 입력해 주세요');
      return;
    }
    Navigator.pop(context, minutes);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('목표 시간 (분)'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(suffixText: '분', errorText: _error),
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
