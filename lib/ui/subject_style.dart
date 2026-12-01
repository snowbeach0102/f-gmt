import 'package:flutter/material.dart';

/// 과목 색 6가지. 라이트에서는 차분한 색, 다크에서는 같은 색을 밝게 쓴다.
/// 이탈(붉은 갈색)·휴식(호박색)·집중(청록)과 헷갈리지 않는 색만 골랐다.
const _light = [
  Color(0xFF3E6FB0), // 파랑
  Color(0xFF7A5BA6), // 보라
  Color(0xFF4C8B5A), // 초록
  Color(0xFFB05C84), // 분홍
  Color(0xFF3A8A94), // 청록
  Color(0xFF8B7355), // 갈색
];

const _dark = [
  Color(0xFF8DB3E8),
  Color(0xFFB79DDD),
  Color(0xFF8CC998),
  Color(0xFFE29BBE),
  Color(0xFF86CBD3),
  Color(0xFFCDB592),
];

/// 과목 번호에 맞는 색. 번호가 범위를 넘으면 돌아가며 쓴다.
Color subjectColor(BuildContext context, int index) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final palette = dark ? _dark : _light;
  return palette[index % palette.length];
}

/// 과목 이름 앞에 붙이는 작은 색 점.
class SubjectDot extends StatelessWidget {
  const SubjectDot({super.key, required this.color, this.size = 10});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// 과목 이름을 색 점과 함께 보여 주는 작은 알약. 과목이 없으면 아무것도 그리지 않는다.
class SubjectTag extends StatelessWidget {
  const SubjectTag({super.key, required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SubjectDot(color: color, size: 8),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
