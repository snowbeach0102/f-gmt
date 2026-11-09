import 'package:flutter/material.dart';

/// 공부하다 막힌 질문을 적는 아래쪽 시트. 저장하면 적은 글자를, 닫으면 null.
///
/// 공부 흐름이 끊기지 않게 한 칸짜리 입력만 둔다. 나중에 기록 탭에서 다시 본다.
Future<String?> showMemoSheet(BuildContext context, {String? subjectName}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _MemoSheet(subjectName: subjectName),
  );
}

class _MemoSheet extends StatefulWidget {
  const _MemoSheet({this.subjectName});

  final String? subjectName;

  @override
  State<_MemoSheet> createState() => _MemoSheetState();
}

class _MemoSheetState extends State<_MemoSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subject = widget.subjectName;
    return Padding(
      // 키보드가 올라오면 입력칸이 가려지지 않게 그만큼 띄운다.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '막힌 질문 메모',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subject == null
                    ? '지금은 짧게 적어 두고, 공부가 끝난 뒤에 풀어 봐요.'
                    : '$subject 공부 중이에요. 짧게 적어 두고 나중에 풀어 봐요.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                autofocus: true,
                minLines: 2,
                maxLines: 4,
                maxLength: 200,
                textInputAction: TextInputAction.newline,
                decoration: const InputDecoration(
                  hintText: '예: 이차함수 꼭짓점 구하는 공식이 헷갈려요',
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _save,
                  child: const Text('저장'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
