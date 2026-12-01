---
name: effective-dart
description: Dart·Flutter 코드를 새로 쓰거나 고칠 때 Effective Dart 규칙을 지킨다. .dart 파일을 만들거나 수정하는 모든 요청(함수·클래스·위젯·테스트 추가, 버그 수정, 리팩터링)에서 코드를 쓰기 전에 사용한다.
---

# Effective Dart 적용

공식 안내: https://dart.dev/effective-dart

1. 코드를 쓰기 **전에** 같은 폴더의 [checklist.md](checklist.md)를 읽는다. 점검 기준은 이 파일 하나다.
2. **이번에 새로 쓰거나 바꾼 코드**에 적용한다. 요청과 상관없는 기존 코드는 고치지 않는다.
3. 다 쓴 뒤 `flutter analyze`와 `flutter test`로 확인한다.
4. `dart format`을 돌렸다면 `git diff`로 요청과 상관없는 줄이 함께 바뀌지 않았는지 본다(`lib/ui/settings_page.dart`에서 실제로 있었던 일).
5. 검수 파일(`.workflow/runs/`)의 "스킬 점검" 칸에는 워크플로우가 checklist.md의 줄을 모두 복사해 넣는다. 한 줄씩 바꾼 코드를 다시 보고 판정한다. 해당하는 코드가 없으면 `[-]`와 이유를 적는다. 기억만으로 `[x]`를 적지 않는다.
