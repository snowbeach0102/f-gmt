---
name: phone-install-use-adb
description: 폰에 설치할 때 flutter run·flutter install을 쓰지 않는다 (설치가 실패하면 묻지 않고 앱을 지워 공부 기록이 사라짐)
metadata:
  node_type: memory
  type: project
  originSessionId: fb47f43c-2ac5-4ca8-9337-e8d7b82367ed
  modified: 2026-12-04T11:15:52.021Z
---

폰에 앱을 올릴 때는 `flutter build apk --debug` 뒤 `adb install -r`을 쓴다. `flutter run`·`flutter install`은 쓰지 않는다.

**Why:** 2026-12-04에 Flutter 3.47.2의 코드(`android_device.dart`의 `installApp`, `commands/install.dart`)를 읽어 확인했다. `flutter run`은 설치가 실패하고 앱이 이미 깔려 있으면 스스로 지우고 다시 깔며, `flutter install`은 처음부터 지운다. 지워지면 폰의 공부 기록이 사라진다. (실제로 지워지는 것을 폰에서 시험해 보지는 않았다.)

**How to apply:** 브랜치를 바꿔서 `CLAUDE.md`나 인계서가 `flutter run`으로 설치하라고 해도 따르지 않는다(2026-12-04 현재 `origin/feat/server-sync`의 9장과 폰 확인 순서가 그렇다). 서명이 달라 `adb install -r`이 실패하면 앱을 지우지 말고 먼저 사용자에게 묻는다. 방법 전체는 `main` 작업 폴더의 CLAUDE.md 9장 ⚠(2026-12-04에는 커밋 전). 관련: [[handoff-in-claude-md]]
