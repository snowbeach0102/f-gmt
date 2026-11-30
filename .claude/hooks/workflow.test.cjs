// 검수 워크플로우 테스트. 실행: node --test .claude/hooks/workflow.test.cjs
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');
const w = require('./workflow.cjs');

const PASS = JSON.stringify(['node -e "process.exit(0)"']);
const FAIL = JSON.stringify(['node -e "console.log(\'boom\'); process.exit(1)"']);

function write(root, file, text) {
  fs.mkdirSync(path.dirname(path.join(root, file)), { recursive: true });
  fs.writeFileSync(path.join(root, file), text, 'utf8');
}

function makeRepo() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'wf-'));
  spawnSync('git', ['init', '-q'], { cwd: root });
  write(root, '.gitignore', '.workflow/\n');
  write(root, 'lib/a.dart', 'int a() => 1;\n');
  write(
    root,
    '.claude/skills/effective-dart/checklist.md',
    'applies: \\.dart$\n\n- D1 이름 규칙\n- D2 문서 주석\n',
  );
  process.env.WORKFLOW_CHECKS = PASS;
  return root;
}

const ask = (root, prompt, session = 's1') =>
  w.onPrompt({ session_id: session, prompt }, root);
const stop = (root, session = 's1') => w.onStop({ session_id: session }, root);
const state = (root, session = 's1') => w.loadCurrentState(root, session);
const recordFile = (root, session = 's1') =>
  path.join(root, w.RUNS, `${state(root, session).name}.md`);
const record = (root, session) => fs.readFileSync(recordFile(root, session), 'utf8');

/** Claude 가 칸을 채우는 것을 흉내 낸다. */
function fill(root, section, body, session = 's1') {
  fs.writeFileSync(recordFile(root, session), w.setSection(record(root, session), section, body));
}

/** 스킬 점검 줄을 모두 통과로 바꾼다. */
function passSkills(root, session = 's1') {
  const body = w
    .getSection(record(root, session), '스킬 점검')
    .replace(/- \[ \] (.*)— 근거: *$/gm, '- [x] $1— 근거: 파일을 열어 확인함');
  fill(root, '스킬 점검', body, session);
}

test('원문을 문장·줄 단위로 나누고 번호 목록과 코드 블록은 깨지 않는다', () => {
  const parts = w.splitRequest(
    '버튼을 추가해 줘. 색은 청록으로!\n---\n1. 테스트도 써 줘\n```\na. b. c\n```\n',
  );
  assert.deepEqual(parts, [
    '버튼을 추가해 줘.',
    '색은 청록으로!',
    '1. 테스트도 써 줘',
    '```\na. b. c\n```',
  ]);
});

test('원문이 아주 길면 40개 이하로 묶고 내용은 버리지 않는다', () => {
  const prompt = Array.from({ length: 100 }, (_, i) => `줄${i}`).join('\n');
  const parts = w.splitRequest(prompt);
  assert.ok(parts.length <= 40);
  assert.equal(parts.join('\n'), prompt);
});

test('요청을 보내면 원문이 파일에 저장되고 Claude 에게 파일 위치를 알려 준다', () => {
  const root = makeRepo();
  const out = ask(root, '함수 두 개를 만들어 줘.\n테스트도 써 줘.');
  assert.match(out.hookSpecificOutput.additionalContext, /검수 파일: \.workflow\/runs\//);
  assert.match(record(root), /> 원1: 함수 두 개를 만들어 줘\./);
  assert.match(record(root), /> 원2: 테스트도 써 줘\./);
});

test('확인 항목이 비어 있으면 끝내지 못한다', () => {
  const root = makeRepo();
  ask(root, '푸시했어?');
  const out = stop(root);
  assert.equal(out.decision, 'block');
  assert.match(out.reason, /비어 있어요/);
});

test('핵심: 원문 한 줄을 빠뜨리면 그 번호와 글을 알려 주며 돌려보낸다', () => {
  const root = makeRepo();
  ask(root, '이름을 바꿔 줘.\n설명 주석도 달아 줘.\n0 이면 빈 글자를 돌려줘.');
  fill(root, '확인 항목', '- [x] R1 (원1~원2) 이름과 주석 — 근거: lib/a.dart 확인함');
  const out = stop(root);
  assert.equal(out.decision, 'block');
  assert.match(out.reason, /원3이\(가\) 어느 항목에도 없어요: "0 이면 빈 글자를 돌려줘\."/);
});

test('원문 칸을 지우거나 고쳐도 저장해 둔 원본으로 판정하고 되돌린다', () => {
  const root = makeRepo();
  ask(root, '첫 번째 일.\n두 번째 일.');
  fill(root, '요청 원문', '> 원1: 첫 번째 일.');
  fill(root, '확인 항목', '- [x] R1 (원1) 첫 일 — 근거: 확인을 마쳤음');
  const out = stop(root);
  assert.match(out.reason, /원2/);
  assert.match(record(root), /> 원2: 두 번째 일\./);
});

test('파일을 안 바꾼 요청은 항목과 근거가 맞으면 한 번에 통과한다', () => {
  const root = makeRepo();
  ask(root, '푸시했어?');
  fill(root, '확인 항목', '- [x] R1 (원1) 푸시 여부 답하기 — 근거: git status -sb 로 확인');
  const out = stop(root);
  assert.equal(out.decision, undefined);
  assert.match(out.systemMessage, /\[검수\] 통과/);
  assert.equal(state(root).status, 'pass');
  assert.equal(stop(root), null, '판정 뒤 변화가 없으면 조용히 지나간다');
});

test('실패 표시·빈 근거·안 한 판정은 통과하지 못한다', () => {
  const root = makeRepo();
  ask(root, '하나.\n둘.\n셋.');
  fill(
    root,
    '확인 항목',
    [
      '- [!] R1 (원1) 하나 — 근거: 테스트가 깨짐',
      '- [x] R2 (원2) 둘 — 근거: ',
      '- [ ] R3 (원3) 셋 — 근거: ',
    ].join('\n'),
  );
  const { reason } = stop(root);
  assert.match(reason, /R1: 실패 상태/);
  assert.match(reason, /R2: "근거:"가 비었거나/);
  assert.match(reason, /R3: 아직 판정하지/);
});

test('원문 번호가 없는 항목, 없는 번호, 이유 없는 "요청 아님"은 거절한다', () => {
  const root = makeRepo();
  ask(root, '안녕.\n일 해 줘.');
  fill(root, '확인 항목', '- [x] R1 일 — 근거: 확인을 마쳤음\n- [x] R2 (원9) 일 — 근거: 확인을 마쳤음');
  fill(root, '요청이 아닌 줄', '- 원1:');
  const { reason } = stop(root);
  assert.match(reason, /R1: 어느 원문에서/);
  assert.match(reason, /R2: 없는 원문 번호예요: 원9/);
  assert.match(reason, /이유가 없는 줄/);
  assert.match(reason, /원1이\(가\) 어느 항목에도 없어요/);
});

test('이유를 적어 뺀 줄은 인정하고 판정에 남긴다', () => {
  const root = makeRepo();
  ask(root, '안녕.\n푸시했는지 알려 줘.');
  fill(root, '확인 항목', '- [x] R1 (원2) 푸시 여부 — 근거: git status 로 확인');
  fill(root, '요청이 아닌 줄', '- 원1: 인사말');
  assert.equal(stop(root).decision, undefined);
  assert.match(record(root), /요청이 아니라고 뺀 줄: 원1/);
});

test('Dart 파일이 바뀌면: 점검 줄 채우기+재검수 요청 → 판정 확인 → 자동 검사', () => {
  const root = makeRepo();
  ask(root, '함수를 바꿔 줘.');
  write(root, 'lib/a.dart', 'int a() => 2;\n');
  fill(root, '확인 항목', '- [x] R1 (원1) 함수 수정 — 근거: lib/a.dart 를 열어 확인');

  // 1) 점검표 파일의 줄이 모두 채워지고(기억이 아니라 파일에서 복사), 재검수를 함께 요청한다
  const first = stop(root);
  assert.match(first.reason, /재검수/);
  assert.match(first.reason, /점검 줄 2개를 채워 넣었어요\(effective-dart\/D1, effective-dart\/D2\)/);
  assert.match(first.reason, /\(수정\) lib\/a\.dart/);
  assert.equal(state(root).blocks, 0, '정상 절차는 실패 횟수에 넣지 않는다');
  assert.match(record(root), /- \[ \] effective-dart\/D1 이름 규칙/);

  // 2) 점검 줄을 판정하지 않으면 끝내지 못한다
  assert.match(stop(root).reason, /effective-dart\/D1: 아직 판정하지/);
  assert.equal(state(root).blocks, 1);
  passSkills(root);

  // 3) 바뀐 파일을 빠뜨린 재검수는 인정하지 않는다
  fill(root, '재검수', '- 전부 다시 봤고 문제 없었어요');
  assert.match(stop(root).reason, /바뀐 파일이 빠졌어요: lib\/a\.dart/);

  // 4) 자동 검사가 실패하면 돌려보낸다
  fill(root, '재검수', '- lib/a.dart: 원1 때문에 수정, diff 확인');
  process.env.WORKFLOW_CHECKS = FAIL;
  const failed = stop(root);
  assert.match(failed.reason, /자동 검사 실패/);
  assert.match(failed.reason, /boom/);

  // 5) 고치면 통과
  process.env.WORKFLOW_CHECKS = PASS;
  const done = stop(root);
  assert.equal(done.decision, undefined);
  assert.match(record(root), /## 자동 검사[^\n]*\n\n- 성공/);
  assert.equal(state(root).status, 'pass');
});

test('점검 줄을 지워도 다시 채워서 빠뜨릴 수 없다', () => {
  const root = makeRepo();
  ask(root, '함수를 바꿔 줘.');
  write(root, 'lib/a.dart', 'int a() => 3;\n');
  fill(root, '확인 항목', '- [x] R1 (원1) 함수 수정 — 근거: lib/a.dart 확인함');
  stop(root);
  fill(root, '스킬 점검', '- [x] effective-dart/D1 이름 — 근거: 파일을 확인함');
  const out = stop(root);
  assert.match(out.reason, /effective-dart\/D2: 아직 판정하지/);
});

test('문서만 바꾼 요청은 점검표와 자동 검사 없이 재검수만 한다', () => {
  const root = makeRepo();
  ask(root, 'README 를 고쳐 줘.');
  write(root, 'README.md', '# 새 글\n');
  fill(root, '확인 항목', '- [x] R1 (원1) README 수정 — 근거: 파일을 열어 확인');
  process.env.WORKFLOW_CHECKS = FAIL; // 돌면 실패한다
  assert.match(stop(root).reason, /재검수/);
  fill(root, '재검수', '- README.md: 원1, 내용 확인');
  assert.equal(stop(root).decision, undefined);
  assert.match(record(root), /코드 파일이 바뀌지 않아 돌리지 않음/);
});

test('3번 돌려보낸 뒤에는 가두지 않고 "미완료"로 남기고, 다음 요청에 넘긴다', () => {
  const root = makeRepo();
  ask(root, '어려운 일.');
  fill(root, '확인 항목', '- [!] R1 (원1) 어려운 일 — 근거: 아직 실패함');
  for (let i = 0; i < w.MAX_BLOCKS; i += 1) assert.equal(stop(root).decision, 'block');
  const last = stop(root);
  assert.equal(last.decision, undefined);
  assert.match(last.systemMessage, /미완료/);
  assert.match(record(root), /결과: \*\*미완료\*\*/);

  ask(root, '다른 일.');
  assert.match(record(root), /- \[ \] 이월1 \(지난 요청에서 넘어옴\) \[.* R1\] 어려운 일/);
  assert.match(record(root), /- \[ \] 이월2 .*원문을 처음부터 다시 대조/, '미완료도 원문을 다시 대조한다');
  fill(root, '확인 항목', '- [x] R1 (원1) 다른 일 — 근거: 확인을 마쳤음');
  assert.match(stop(root).reason, /이월1: 지난 요청에서 넘어온 항목이 지워졌어요/);
});

test('"사용자 답 기다림"은 끝낼 수 있지만 다음 요청의 파일로 넘어간다', () => {
  const root = makeRepo();
  ask(root, '색을 바꿔 줘.');
  fill(root, '확인 항목', '- [~] R1 (원1) 색 바꾸기 — 근거: 어떤 색인지 질문함');
  const out = stop(root);
  assert.equal(out.decision, undefined);
  assert.match(out.systemMessage, /사용자 답 기다림.*남은 것: R1/);
  ask(root, '청록으로.');
  assert.match(record(root), /이월1 .*색 바꾸기/);
});

test('"확인 못 함"은 통과로 숨기지 않고 "부분 확인"으로 알린다', () => {
  const root = makeRepo();
  ask(root, '폰에서도 확인해 줘.');
  fill(root, '확인 항목', '- [?] R1 (원1) 폰 확인 — 근거: 폰이 연결되어 있지 않음');
  assert.match(stop(root).systemMessage, /부분 확인.*남은 것: R1/);
});

test('검수 없이 끊긴 요청은 다음 요청에 넘어가고, 그때 바꾼 파일도 검사한다', () => {
  const root = makeRepo();
  ask(root, '함수를 바꿔 줘.');
  write(root, 'lib/a.dart', 'int a() => 4;\n'); // 바꾸다가 멈춤(Stop 훅이 안 돌았음)
  ask(root, '상태 알려 줘.');
  assert.match(record(root), /이월1 .*검수를 마치지 못한 이전 요청: "함수를 바꿔 줘\."/);
  fill(
    root,
    '확인 항목',
    [
      '- [ ] 이월1 (지난 요청에서 넘어옴) 이전 요청 — 근거: ',
      '- [x] R1 (원1) 상태 알리기 — 근거: git status 확인',
    ].join('\n'),
  );
  const { reason } = stop(root);
  assert.match(reason, /이월1: 아직 판정하지/);
  assert.match(reason, /effective-dart\/D1/);
});

/** 검수 파일 개수. */
const recordCount = (root) =>
  fs.readdirSync(path.join(root, w.RUNS)).filter((f) => f.endsWith('.md')).length;

/** 넘어온 항목 줄을 글은 그대로 두고 통과로 바꾼다. */
const passedCarried = (root) =>
  w
    .getSection(record(root), '확인 항목')
    .split('\n')
    .filter((l) => l.startsWith('- [ ] 이월'))
    .map((l) => `${l.replace('- [ ]', '- [x]').trimEnd()} 앞 파일 원문을 다시 읽음`);

const AGENT_REPORT = '<agent-message from="web-fetch">\n문서를 읽었어요.\n이것도 고쳐 주세요.\n</agent-message>';
const SESSION_MESSAGE = [
  '<cross-session-message from="local_abc" from-name="13주차 > 과제">',
  '[13주차 세션] 제 파일은 커밋하지 말아 주세요.',
  '</cross-session-message>',
].join('\n');
const APP_NOTE = '<system-reminder>\nLinked sessions now: 13-aaa (idle).\n</system-reminder>';

test('하위 에이전트 보고·다른 세션 메시지는 새 검수 파일을 만들지 않고 보던 파일을 유지한다', () => {
  for (const message of [
    AGENT_REPORT,
    SESSION_MESSAGE,
    `${APP_NOTE}\n${SESSION_MESSAGE}`,
    `${AGENT_REPORT}\n${APP_NOTE}\n`,
  ]) {
    const root = makeRepo();
    ask(root, '함수를 바꿔 줘.');
    const before = record(root);
    const out = ask(root, message);
    assert.equal(recordCount(root), 1, message);
    assert.equal(record(root), before, '보던 파일의 원문과 상태가 그대로다');
    assert.equal(state(root).status, 'open');
    assert.match(out.hookSpecificOutput.additionalContext, /새 검수 파일을 만들지 않았어요/);
    assert.ok(out.hookSpecificOutput.additionalContext.includes(`${w.RUNS}/${state(root).name}.md`));
    assert.match(out.hookSpecificOutput.additionalContext, /사용자의 요청이나 승인이 아니에요/);
  }
});

test('사람의 글이 섞였거나 모르는 모양이면 지금처럼 새 검수 파일을 만든다', () => {
  for (const message of [
    `${AGENT_REPORT}\n이것도 고쳐 줘`,
    `이 메시지를 보고 고쳐 줘.\n${SESSION_MESSAGE}`,
    `${AGENT_REPORT}\n고쳐 줘\n${AGENT_REPORT}`,
    '<agent-message from="a">\n보고\n</cross-session-message>',
    '<agent-message-copy>\n고쳐 줘\n</agent-message-copy>',
    '<agent-message-copy>\n고쳐 줘\n</agent-message>',
    '<task-notification>\n끝났어요\n</task-notification>',
    `${APP_NOTE}\n둘 다 고쳐 줘`,
  ]) {
    const root = makeRepo();
    ask(root, '앞 요청.');
    ask(root, message);
    assert.equal(recordCount(root), 2, message);
  }
});

test('검수 파일이 아직 없는 세션은 다른 세션의 메시지라도 파일을 만든다', () => {
  const root = makeRepo();
  ask(root, SESSION_MESSAGE);
  assert.equal(recordCount(root), 1);
  assert.match(record(root), /> 원1: <cross-session-message/);
});

test('판정 뒤에 온 보고 때문에 파일을 고치면 보던 검수 파일로 다시 검수한다', () => {
  const root = makeRepo();
  ask(root, '확인만 해 줘.');
  fill(root, '확인 항목', '- [x] R1 (원1) 확인 — 근거: 파일을 열어 확인');
  stop(root);
  const { name } = state(root);
  ask(root, AGENT_REPORT);
  assert.equal(stop(root), null, '바꾼 것이 없으면 조용히 지나간다');
  write(root, 'lib/a.dart', 'int a() => 6;\n');
  assert.equal(stop(root).decision, 'block');
  assert.equal(state(root).name, name);
});

test('핵심: 판정 전 파일이 밀리면 연결 안 한 원문 줄이 있어도 원문 다시 대조 항목이 넘어온다', () => {
  const root = makeRepo();
  ask(root, '가 기능을 넣어 줘.\n나 기능도 넣어 줘.');
  const first = state(root).name;
  fill(root, '확인 항목', '- [ ] R1 (원1) 가 기능 — 근거: '); // 원2는 아직 안 옮김
  ask(root, '상태 알려 줘.');
  assert.match(record(root), /- \[ \] 이월1 .* R1\] 가 기능/);
  assert.ok(
    record(root).includes(`이월2 (지난 요청에서 넘어옴) [${first}] 검수를 마치지 못한 이전 요청`),
  );
  assert.match(record(root), /원문을 처음부터 다시 대조/);

  // 이 항목을 지우면 끝내지 못한다
  fill(
    root,
    '확인 항목',
    [passedCarried(root)[0], '- [x] R2 (원1) 상태 알리기 — 근거: git status 확인'].join('\n'),
  );
  assert.match(stop(root).reason, /이월2: 지난 요청에서 넘어온 항목이 지워졌어요/);
});

test('넘어올 항목이 20개를 넘어도 원문 다시 대조 항목은 잘리지 않는다', () => {
  const root = makeRepo();
  ask(root, '많은 일.');
  fill(
    root,
    '확인 항목',
    Array.from({ length: 25 }, (_, i) => `- [ ] R${i + 1} (원1) 일 ${i + 1} — 근거: `).join('\n'),
  );
  ask(root, '다음.');
  const { carried } = state(root);
  assert.equal(carried.length, 20);
  assert.match(carried[carried.length - 1].text, /원문을 처음부터 다시 대조/);
});

test('넘어온 발췌에 "(원2)" 같은 글이 있어도 새 요청의 원문을 연결한 것으로 치지 않는다', () => {
  const root = makeRepo();
  ask(root, '표(원2) 모양을 고쳐 줘.');
  ask(root, '하나.\n둘.');
  fill(
    root,
    '확인 항목',
    [...passedCarried(root), '- [x] R1 (원1) 하나 — 근거: 확인을 마쳤음'].join('\n'),
  );
  assert.match(stop(root).reason, /원2이\(가\) 어느 항목에도 없어요: "둘\."/);
});

test('판정한 뒤에 파일이 또 바뀌면 다시 검수한다', () => {
  const root = makeRepo();
  ask(root, '확인만 해 줘.');
  fill(root, '확인 항목', '- [x] R1 (원1) 확인 — 근거: 파일을 열어 확인');
  stop(root);
  write(root, 'lib/a.dart', 'int a() => 5;\n');
  assert.equal(stop(root).decision, 'block');
});

test('세션마다 검수 파일이 따로이고, 파일이 없는 세션은 알리고 지나간다', () => {
  const root = makeRepo();
  ask(root, '하나.', 'aaaa');
  ask(root, '둘.', 'bbbb');
  assert.notEqual(state(root, 'aaaa').name, state(root, 'bbbb').name);
  const out = stop(root, 'cccc');
  assert.equal(out.decision, undefined);
  assert.match(out.systemMessage, /검수 파일이 없어요/);
});

test('명령줄로 실행해도 동작하고, 입력이 깨져도 대화를 가두지 않는다', () => {
  const root = makeRepo();
  const run = (mode, input) =>
    spawnSync('node', [path.join(__dirname, 'workflow.cjs'), mode], {
      input,
      encoding: 'utf8',
      env: { ...process.env, CLAUDE_PROJECT_DIR: root },
    });
  const prompted = run('prompt', JSON.stringify({ session_id: 'cli', prompt: '한글 요청이야.' }));
  assert.equal(prompted.status, 0);
  assert.equal(JSON.parse(prompted.stdout).hookSpecificOutput.hookEventName, 'UserPromptSubmit');
  assert.equal(JSON.parse(run('stop', JSON.stringify({ session_id: 'cli' })).stdout).decision, 'block');
  const broken = run('stop', 'not json');
  assert.equal(broken.status, 0);
  assert.match(JSON.parse(broken.stdout).systemMessage, /워크플로우 오류/);
});
