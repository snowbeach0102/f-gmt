applies: \.dart$

<!--
위 applies 는 정규식이다. 이 모양의 파일이 바뀌면 워크플로우(.claude/hooks/workflow.cjs)가
아래 "- D번호" 줄을 검수 파일의 "스킬 점검" 칸에 모두 복사한다.
줄을 더하거나 빼면 다음 검수부터 바로 반영된다.
따옴표 안은 dart.dev/effective-dart 의 규칙 제목 그대로다(2026-11-30 확인).
-->

- D1 이름: 타입은 UpperCamelCase, 그 밖의 이름과 상수는 lowerCamelCase, 파일은 lowercase_with_underscores. "DO name types using UpperCamelCase" (style)
- D2 import 순서: dart: 먼저, 그다음 package:, 상대 경로는 뒤. "DO place dart: imports before other imports" (style)
- D3 if·for 같은 흐름 제어문에는 중괄호를 쓴다. "DO use curly braces for all flow control statements" (style)
- D4 새로 만든 공개 API에는 /// 문서 주석을 달고 첫 문장은 한 문장 요약으로 쓴다. "PREFER writing doc comments for public APIs" (documentation)
- D5 함수 선언에는 반환 타입과 매개변수 타입을 적는다. "DO annotate return types on function declarations" (design)
- D6 파일 밖에서 쓰지 않는 선언은 _ 로 비공개로 둔다. "PREFER making declarations private" (design)
- D7 바뀌지 않는 필드·최상위 변수는 final 로 두고, 변수를 null 로 직접 초기화하지 않는다. "PREFER making fields and top-level variables final" (design), "DON'T explicitly initialize variables to null" (usage)
- D8 on 절 없는 catch 로 오류를 받아 버려 조용히 삼키지 않는다. "AVOID catches without on clauses" (usage)
