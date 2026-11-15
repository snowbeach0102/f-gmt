# Claude 메모리 사본 (다른 컴퓨터로 옮기기용)

Claude Code의 "메모리"는 **컴퓨터마다 따로** 저장된다(이 PC에서는 `C:\Users\<사용자>\.claude\projects\<프로젝트 폴더 이름>\memory\`). 그래서 노트북에서 Claude를 켜면 이 PC에서 쌓은 메모리가 **없다**. 이 폴더는 이 PC의 메모리 4개 파일을 저장소에 **그대로 복사한 사본**이다.

- 원본은 이 PC의 메모리 폴더이고, 이 폴더는 2026-11-15 시점의 사본이고, 2026-11-16에 이 PC(`poby2`, 저장소 `C:-gmt`)에서 `next-conscious-return-nudge.md`와 `MEMORY.md`를 현재 상태로 직접 고쳤다(원본 메모리 폴더와 다를 수 있다).
- 같은 내용(작업 규칙, 인계서 규칙)은 `CLAUDE.md`에도 적혀 있다. Claude는 이 저장소 폴더에서 시작하면 `CLAUDE.md`를 자동으로 읽으므로, **아래 복원을 하지 않아도 규칙은 전해진다.** 메모리 복원은 있으면 더 좋은 보조 수단이다.

## 노트북에서 복원하는 법

노트북에서 Claude Code를 이 저장소 폴더에서 한 번 열었다가 닫으면 메모리 폴더가 생긴다. 폴더 이름은 저장소 경로를 `-`로 바꾼 것이다. (이 PC는 `C:\f_gmt\f_gmt_main` → `C--f-gmt-f-gmt-main`. 노트북의 경로가 다르면 폴더 이름도 다르다.)

1. 노트북의 메모리 폴더 위치를 찾는다: `C:\Users\<사용자>\.claude\projects\<경로를 바꾼 이름>\memory\`
2. 이 폴더의 `*.md` 4개(`MEMORY.md`, `focus-recovery-app-rules.md`, `handoff-in-claude-md.md`, `next-conscious-return-nudge.md`)를 그 폴더에 복사한다. `README.md`(이 파일)는 복사하지 않는다.
3. 이미 노트북에 같은 이름의 메모리가 있으면 덮어쓰기 전에 내용을 비교한다.

Claude에게 직접 시켜도 된다: "docs/claude_memory의 파일을 이 컴퓨터의 Claude 메모리 폴더로 복사해 줘."

## 주의

- 이 폴더를 고쳐도 메모리가 바뀌지 않는다. 메모리는 Claude가 읽는 곳(위 폴더)의 파일이다. 이 사본이 낡으면 다시 복사한다.
- 메모리에 개인 연락처·비밀번호는 넣지 않았다. 넣지 않는다.
- 대화 기록(transcript) 자체는 옮겨지지 않는다. 그 안의 해결 안 된 일은 `CLAUDE.md` 인계서에 모두 옮겨 두었다.
