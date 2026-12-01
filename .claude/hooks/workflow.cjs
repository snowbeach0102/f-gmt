#!/usr/bin/env node
// 요청 검수 워크플로우 (Claude Code 훅). 설명: docs/에이전트_워크플로우.md
//
//   node workflow.cjs prompt  ← UserPromptSubmit: 요청 원문을 검수 파일에 저장한다
//                               (하위 에이전트 보고·다른 세션 메시지는 보던 파일을 유지한다)
//   node workflow.cjs stop    ← Stop: 검수 파일을 기준으로 판정하고, 부족하면 돌려보낸다
//
// 판정 재료는 대화 기억이 아니라 파일이다.
//   .workflow/runs/<이름>.md    사람이 읽는 검수 기록 (Claude 는 정해진 칸만 채운다)
//   .workflow/runs/<이름>.json  원문 줄·시작 때 파일 목록·돌려보낸 횟수 (스크립트만 쓴다)
//   .workflow/sessions/<세션>.json  이 세션의 지금 검수 파일 이름
'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { spawnSync } = require('child_process');

const MAX_BLOCKS = 3; // 문제가 있어 돌려보내는 최대 횟수 (재검수 요청은 세지 않는다)
const MAX_SEGMENTS = 40; // 원문 줄이 이보다 많으면 묶는다 (긴 붙여넣기 대비)
const MAX_CARRIED = 20;
const REVIEW_FILE_LIMIT = 30; // 바뀐 파일이 이보다 많으면 재검수에서 파일 이름 전부를 요구하지 않는다
const MIN_EVIDENCE = 5; // "근거:" 뒤 최소 글자 수
// 새 폴더에서 처음 돌린 flutter test 가 10분 걸린 적이 있다(두 번째는 98초).
const CHECK_TIMEOUT_MS = 10 * 60 * 1000;
const RUNS = '.workflow/runs';
const SESSIONS = '.workflow/sessions';
const DEFAULT_CHECKS = ['flutter analyze', 'flutter test'];
const CODE_FILE = /\.dart$|(^|\/)(pubspec\.yaml|pubspec\.lock|analysis_options\.yaml)$/;
// 도구가 알아서 다시 만드는 파일은 "바뀐 파일"로 치지 않는다.
const IGNORED = [
  /^\.workflow\//,
  /(^|\/)generated_plugin[^/]*$/,
  /(^|\/)GeneratedPluginRegistrant\.[a-z]+$/i,
];

const SEC = {
  source: '요청 원문',
  items: '확인 항목',
  skip: '요청이 아닌 줄',
  skills: '스킬 점검',
  review: '재검수',
  checks: '자동 검사',
  verdict: '판정',
};

const STATUS_LABEL = {
  pass: '통과',
  partial: '부분 확인 (확인 못 한 항목이 있음)',
  waiting: '사용자 답 기다림',
  incomplete: '미완료',
  moved: '다음 요청으로 넘김',
};

// ───────────────────────── 원문 나누기 ─────────────────────────

/** 요청 글을 줄·문장 단위로 나눈다. 코드 블록은 한 덩어리로 둔다. */
function splitRequest(prompt) {
  const text = String(prompt || '').replace(/\r\n?/g, '\n').trim();
  if (!text) return [];
  const units = [];
  let fence = null;
  for (const raw of text.split('\n')) {
    if (fence) {
      fence.push(raw);
      if (/^\s*```/.test(raw)) {
        units.push(fence.join('\n'));
        fence = null;
      }
      continue;
    }
    if (/^\s*```/.test(raw)) {
      fence = [raw];
      continue;
    }
    const line = raw.trim();
    if (!line || /^[-=*_>#|\s]+$/.test(line)) continue; // 구분선·빈 인용
    // 마침표·물음표·느낌표 뒤에서 나눈다. "1. 할 일" 같은 번호는 나누지 않는다.
    for (const part of line.split(/(?<=[.!?。])(?<!^(?:[-*>]\s+)?\d{1,3}\.)\s+/)) {
      if (part.trim()) units.push(part.trim());
    }
  }
  if (fence) units.push(fence.join('\n'));
  if (units.length <= MAX_SEGMENTS) return units;
  const size = Math.ceil(units.length / MAX_SEGMENTS);
  const grouped = [];
  for (let i = 0; i < units.length; i += size) {
    grouped.push(units.slice(i, i + size).join('\n'));
  }
  return grouped;
}

// ───────────────────────── 새 요청인지 가리기 ─────────────────────────

// 하위 에이전트의 보고와 다른 세션의 메시지는 이 태그에 싸여서 온다(2026-11-30 에 본 모양).
const RELAY_TAGS = ['agent-message', 'cross-session-message'];

/** 앱이 글 앞뒤에 붙이는 <system-reminder> 안내를 뗀 글. 원문 저장에는 쓰지 않는다. */
function withoutAppNotes(prompt) {
  const open = '<system-reminder>';
  const close = '</system-reminder>';
  let text = String(prompt || '').trim();
  while (text.startsWith(open) && text.includes(close)) {
    text = text.slice(text.indexOf(close) + close.length).trim();
  }
  while (text.endsWith(close) && text.includes(open)) {
    text = text.slice(0, text.lastIndexOf(open)).trim();
  }
  return text;
}

/** 받은 글 전체가 보고나 메시지 하나인지 본다. 다른 글이 섞였으면 사람의 요청으로 본다. */
function isRelayedOnly(prompt) {
  const text = withoutAppNotes(prompt);
  return RELAY_TAGS.some(
    (tag) =>
      new RegExp(`^<${tag}[\\s>]`).test(text) &&
      text.endsWith(`</${tag}>`) &&
      text.split(`</${tag}>`).length === 2,
  );
}

// ───────────────────────── 파일 변화 ─────────────────────────

function sha1(data) {
  return crypto.createHash('sha1').update(data).digest('hex');
}

/** git 이 보는 파일(추적 + 무시되지 않은 새 파일)의 내용 지문. git 이 없으면 null. */
function snapshot(root) {
  const result = spawnSync(
    'git',
    ['ls-files', '-z', '--cached', '--others', '--exclude-standard'],
    { cwd: root, maxBuffer: 64 * 1024 * 1024 },
  );
  if (result.status !== 0) return null;
  const files = {};
  for (const file of result.stdout.toString('utf8').split('\0')) {
    if (!file || IGNORED.some((re) => re.test(file))) continue;
    try {
      const full = path.join(root, file);
      const stat = fs.statSync(full);
      if (!stat.isFile()) continue;
      files[file] =
        stat.size > 2 * 1024 * 1024
          ? `big:${stat.size}:${Math.round(stat.mtimeMs)}`
          : sha1(fs.readFileSync(full));
    } catch {
      // 지워진 파일: 목록에서 빠지면 "삭제"로 보인다.
    }
  }
  return files;
}

function diffFiles(before, after) {
  if (!before || !after) return [];
  const changed = [];
  for (const file of Object.keys(after)) {
    if (!(file in before)) changed.push({ path: file, kind: '추가' });
    else if (before[file] !== after[file]) changed.push({ path: file, kind: '수정' });
  }
  for (const file of Object.keys(before)) {
    if (!(file in after)) changed.push({ path: file, kind: '삭제' });
  }
  return changed.sort((a, b) => a.path.localeCompare(b.path));
}

function codeFingerprint(files) {
  const lines = Object.keys(files || {})
    .filter((f) => CODE_FILE.test(f))
    .sort()
    .map((f) => `${f}:${files[f]}`);
  return sha1(lines.join('\n'));
}

// ───────────────────────── 검수 파일 읽고 쓰기 ─────────────────────────

function sectionRange(lines, name) {
  const start = lines.findIndex((l) => l.startsWith(`## ${name}`));
  if (start < 0) return null;
  let end = start + 1;
  while (end < lines.length && !lines[end].startsWith('## ')) end += 1;
  return { start, end };
}

function getSection(md, name) {
  const lines = md.replace(/\r\n?/g, '\n').split('\n');
  const range = sectionRange(lines, name);
  return range ? lines.slice(range.start + 1, range.end).join('\n') : '';
}

function setSection(md, name, body) {
  const lines = md.replace(/\r\n?/g, '\n').split('\n');
  const block = ['', ...body.replace(/\n+$/, '').split('\n'), ''];
  const range = sectionRange(lines, name);
  if (!range) return [...lines, `## ${name}`, ...block].join('\n');
  lines.splice(range.start + 1, range.end - range.start - 1, ...block);
  return lines.join('\n');
}

function stripComments(text) {
  return text.replace(/<!--[\s\S]*?-->/g, '');
}

/** "(원1, 원3~원5)" 처럼 괄호 안에 적은 원문 번호를 읽는다. */
function parseNumbers(text) {
  const numbers = [];
  const re = /원\s*(\d+)(?:\s*[~∼–-]\s*(?:원\s*)?(\d+))?/g;
  let match;
  while ((match = re.exec(text))) {
    const from = Number(match[1]);
    const to = match[2] ? Number(match[2]) : from;
    if (to < from || to - from > 200) numbers.push(from);
    else for (let n = from; n <= to; n += 1) numbers.push(n);
  }
  return numbers;
}

/** "- [x] R1 (원1) 할 일 — 근거: …" 꼴의 줄을 읽는다. */
function parseRows(sectionText) {
  const rows = [];
  for (const line of stripComments(sectionText).split('\n')) {
    const match = /^\s*[-*]\s*\[([ xX!?~-])\]\s*(.*)$/.exec(line);
    if (!match) continue;
    const rest = match[2].trim();
    const at = rest.lastIndexOf('근거:');
    const head = (at < 0 ? rest : rest.slice(0, at)).replace(/\s*[—–|-]\s*$/, '').trim();
    const id = head.split(/\s+/)[0] || '';
    const refs = [];
    for (const group of head.match(/\([^()]*원\s*\d+[^()]*\)/g) || []) {
      refs.push(...parseNumbers(group));
    }
    rows.push({
      mark: match[1].toLowerCase(),
      id,
      text: head.slice(id.length).trim(),
      evidence: at < 0 ? '' : rest.slice(at + 3).trim(),
      refs,
    });
  }
  return rows;
}

/** "요청이 아닌 줄" 칸: "- 원3: 이유". 이유가 없으면 인정하지 않는다. */
function parseSkips(sectionText) {
  const skips = [];
  for (const line of stripComments(sectionText).split('\n')) {
    const match = /^\s*[-*]\s*(원[^:]*):\s*(.*)$/.exec(line);
    if (!match) continue;
    skips.push({ numbers: parseNumbers(match[1]), reason: match[2].trim() });
  }
  return skips;
}

function renderSource(segments) {
  const lines = ['(자동 저장. 여기를 고쳐도 판정에는 저장해 둔 원본을 써요)', ''];
  segments.forEach((segment, index) => {
    const [first, ...others] = segment.split('\n');
    lines.push(`> 원${index + 1}: ${first}`);
    for (const other of others) lines.push(`>     ${other}`);
  });
  return lines.join('\n');
}

function renderRecord(state) {
  const carried = state.carried.map(
    (c) => `- [ ] ${c.id} (지난 요청에서 넘어옴) ${c.text} — 근거: `,
  );
  return [
    `# 검수 기록 ${state.name}`,
    '',
    `- 시작: ${state.startedAt}`,
    '',
    '> 이 파일은 `.claude/hooks/workflow.cjs`가 만들었어요. **"확인 항목"·"요청이 아닌 줄"·"스킬 점검"·"재검수" 칸만** 채우세요.',
    '> 상태: `[ ]` 아직 · `[x]` 통과 · `[!]` 실패 · `[?]` 확인 못 함 · `[~]` 사용자 답 기다림 · `[-]` 해당 없음',
    '> 항목 형식: `- [x] R1 (원1, 원2) 할 일 — 근거: 무엇으로 어떻게 확인했는지`',
    '',
    `## ${SEC.source}`,
    '',
    renderSource(state.segments),
    '',
    `## ${SEC.items}`,
    '',
    '<!-- 원문의 모든 번호가 항목 하나 이상에 (원N) 으로 연결돼야 해요. -->',
    ...carried,
    '',
    `## ${SEC.skip}`,
    '',
    '<!-- 배경 설명·인사처럼 할 일이 아닌 줄만: "- 원3: 이유" -->',
    '',
    `## ${SEC.skills}`,
    '',
    '<!-- 해당 파일이 바뀌면 워크플로우가 점검 줄을 채워요. -->',
    '',
    `## ${SEC.review}`,
    '',
    '<!-- 파일이 바뀐 요청만. 워크플로우가 요청하면 적어요. -->',
    '',
    `## ${SEC.checks} (워크플로우가 씀)`,
    '',
    `## ${SEC.verdict} (워크플로우가 씀)`,
    '',
  ].join('\n');
}

// ───────────────────────── 상태 파일 ─────────────────────────

function safeId(id) {
  return String(id || 'unknown').replace(/[^A-Za-z0-9_-]/g, '_').slice(0, 80);
}

function recordPath(root, name, ext = 'md') {
  return path.join(root, RUNS, `${name}.${ext}`);
}

function saveState(root, state) {
  fs.writeFileSync(recordPath(root, state.name, 'json'), JSON.stringify(state, null, 1), 'utf8');
}

function loadCurrentState(root, sessionId) {
  try {
    const pointer = path.join(root, SESSIONS, `${safeId(sessionId)}.json`);
    const { name } = JSON.parse(fs.readFileSync(pointer, 'utf8'));
    return JSON.parse(fs.readFileSync(recordPath(root, name, 'json'), 'utf8'));
  } catch {
    return null;
  }
}

function readRecord(root, state) {
  try {
    return fs.readFileSync(recordPath(root, state.name), 'utf8');
  } catch {
    return renderRecord(state); // 파일을 지웠으면 빈 기록을 다시 만든다.
  }
}

function writeRecord(root, state, md) {
  fs.writeFileSync(recordPath(root, state.name), md, 'utf8');
}

function stamp(date) {
  const two = (n) => String(n).padStart(2, '0');
  const day = `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}`;
  const time = `${two(date.getHours())}:${two(date.getMinutes())}:${two(date.getSeconds())}`;
  return { human: `${day} ${time}`, compact: `${day.replace(/-/g, '')}-${time.replace(/:/g, '')}` };
}

function excerpt(text, length = 60) {
  const flat = String(text).replace(/\s+/g, ' ').trim();
  return flat.length > length ? `${flat.slice(0, length)}…` : flat;
}

// ───────────────────────── 스킬 점검표 ─────────────────────────

/** .claude/skills/<이름>/checklist.md 를 모두 읽는다. */
function loadChecklists(root) {
  const base = path.join(root, '.claude', 'skills');
  let names = [];
  try {
    names = fs.readdirSync(base);
  } catch {
    return [];
  }
  const lists = [];
  for (const skill of names.sort()) {
    let text;
    try {
      text = fs.readFileSync(path.join(base, skill, 'checklist.md'), 'utf8').replace(/\r\n?/g, '\n');
    } catch {
      continue;
    }
    const applies = /^applies:\s*(.+)$/m.exec(text);
    if (!applies) continue;
    const rows = [];
    const re = /^-\s+([A-Z]+\d+)\s+(.+)$/gm;
    let match;
    while ((match = re.exec(text))) {
      rows.push({ id: `${skill}/${match[1]}`, text: match[2].trim() });
    }
    lists.push({ skill, applies: new RegExp(applies[1].trim()), rows });
  }
  return lists;
}

function requiredSkillRows(checklists, changed) {
  const required = [];
  for (const list of checklists) {
    const hit = changed.some((c) => c.kind !== '삭제' && list.applies.test(c.path));
    if (hit) required.push(...list.rows);
  }
  return required;
}

/** 점검 줄이 없으면(또는 지웠으면) 파일 목록 그대로 다시 채운다. */
function addMissingSkillRows(md, required) {
  const body = getSection(md, SEC.skills);
  const present = new Set(parseRows(body).map((r) => r.id));
  const missing = required.filter((r) => !present.has(r.id));
  if (!missing.length) return { md, added: [] };
  const lines = missing.map((r) => `- [ ] ${r.id} ${r.text} — 근거: `);
  return {
    md: setSection(md, SEC.skills, `${body.trim()}\n${lines.join('\n')}`.trim()),
    added: missing.map((r) => r.id),
  };
}

/** 파일이 바뀐 요청에 한 번 보내는 마지막 대조 요청. */
function reviewRequest(file, state, changed, added) {
  return [
    '파일이 바뀐 요청이라 마지막으로 한 번 더 대조해요.',
    added.length
      ? `0. "${SEC.skills}" 칸에 점검 줄 ${added.length}개를 채워 넣었어요(${added.join(', ')}). 바꾼 코드를 보며 한 줄씩 판정하세요.`
      : '',
    `1. ${file} 의 원문(원1~원${state.segments.length})을 처음부터 다시 읽고, 빠진 요청이 있으면 고치세요.`,
    '2. 바뀐 파일을 하나씩 열거나 diff 로 보고, 요청하지 않은 변경이 섞였는지 확인하세요.',
    `3. "${SEC.review}" 칸에 파일마다 한 줄씩 적으세요: "- 경로: 어느 원문 때문에 바꿨고 무엇을 확인했는지"`,
    ...changed.slice(0, REVIEW_FILE_LIMIT).map((c) => `   - (${c.kind}) ${c.path}`),
    changed.length > REVIEW_FILE_LIMIT ? `   - … 외 ${changed.length - REVIEW_FILE_LIMIT}개` : '',
  ]
    .filter(Boolean)
    .join('\n');
}

// ───────────────────────── 판정 ─────────────────────────

function judge(row, label) {
  if (row.mark === ' ') return `${label}: 아직 판정하지 않았어요.`;
  if (row.mark === '!') {
    return `${label}: 실패 상태예요. 고쳐서 다시 확인하거나, 못 하면 [?](확인 못 함)·[~](사용자 답 기다림)로 바꾸고 이유를 적으세요.`;
  }
  if (row.evidence.length < MIN_EVIDENCE) return `${label}: "근거:"가 비었거나 너무 짧아요.`;
  return null;
}

function validateRecord(md, state, required) {
  const problems = [];
  const items = parseRows(getSection(md, SEC.items));
  const total = state.segments.length;
  if (!items.length) {
    problems.push(`"${SEC.items}" 칸이 비어 있어요. 원문 줄을 빠짐없이 항목으로 옮기세요.`);
  }

  const seen = new Set();
  const covered = new Set();
  const carriedIds = new Set(state.carried.map((c) => c.id));
  for (const item of items) {
    if (seen.has(item.id)) problems.push(`${item.id}: 같은 항목 번호가 두 번 있어요.`);
    seen.add(item.id);
    const wrong = item.refs.filter((n) => n < 1 || n > total);
    if (wrong.length) problems.push(`${item.id}: 없는 원문 번호예요: ${wrong.map((n) => `원${n}`).join(', ')}`);
    if (!item.refs.length && !carriedIds.has(item.id)) {
      problems.push(`${item.id}: 어느 원문에서 온 항목인지 (원N)을 적으세요.`);
    }
    item.refs.forEach((n) => covered.add(n));
    const problem = judge(item, item.id);
    if (problem) problems.push(problem);
  }
  for (const id of carriedIds) {
    if (!seen.has(id)) problems.push(`${id}: 지난 요청에서 넘어온 항목이 지워졌어요. 다시 적고 판정하세요.`);
  }

  const skipped = new Set();
  for (const skip of parseSkips(getSection(md, SEC.skip))) {
    if (skip.reason.length < 2) problems.push(`"${SEC.skip}" 칸: 이유가 없는 줄이 있어요.`);
    else skip.numbers.forEach((n) => skipped.add(n));
  }

  if (items.length) {
    const uncovered = [];
    for (let n = 1; n <= total; n += 1) {
      if (!covered.has(n) && !skipped.has(n)) uncovered.push(n);
    }
    for (const n of uncovered.slice(0, 10)) {
      problems.push(`원${n}이(가) 어느 항목에도 없어요: "${excerpt(state.segments[n - 1])}"`);
    }
    if (uncovered.length > 10) problems.push(`연결 안 된 원문이 ${uncovered.length - 10}개 더 있어요.`);
  }

  const skillRows = parseRows(getSection(md, SEC.skills));
  for (const need of required) {
    const row = skillRows.find((r) => r.id === need.id);
    const problem = row ? judge(row, need.id) : `${need.id}: 점검 줄이 없어요.`;
    if (problem) problems.push(problem);
  }

  const judgedSkills = skillRows.filter((r) => required.some((n) => n.id === r.id));
  return { problems, items, skillRows: judgedSkills, skipped: [...skipped].sort((a, b) => a - b) };
}

function validateReview(md, changed) {
  const text = stripComments(getSection(md, SEC.review)).trim();
  if (text.length < 10) return [`"${SEC.review}" 칸이 비어 있어요.`];
  if (changed.length > REVIEW_FILE_LIMIT) return [];
  return changed
    .filter((c) => !text.includes(c.path))
    .slice(0, 10)
    .map((c) => `"${SEC.review}" 칸에 바뀐 파일이 빠졌어요: ${c.path}`);
}

// ───────────────────────── 자동 검사 ─────────────────────────

function checkCommands() {
  // 테스트에서만 바꾼다.
  return process.env.WORKFLOW_CHECKS ? JSON.parse(process.env.WORKFLOW_CHECKS) : DEFAULT_CHECKS;
}

function runCheck(root, command) {
  const started = Date.now();
  const result = spawnSync(command, {
    cwd: root,
    shell: true,
    encoding: 'utf8',
    timeout: CHECK_TIMEOUT_MS,
    maxBuffer: 32 * 1024 * 1024,
  });
  const lines = `${result.stdout || ''}\n${result.stderr || ''}`
    .split(/\r\n|\n|\r/)
    .filter((l) => l.trim());
  return {
    command,
    ok: result.status === 0,
    exit: result.status === null ? '시간 초과 또는 실행 실패' : result.status,
    seconds: Math.round((Date.now() - started) / 1000),
    tail: lines.slice(-15).map((l) => (l.length > 200 ? `${l.slice(0, 200)}…` : l)),
  };
}

function renderChecks(results) {
  const lines = [];
  for (const r of results) {
    lines.push(`- ${r.ok ? '성공' : '실패'}: \`${r.command}\` (종료 코드 ${r.exit}, ${r.seconds}초)`);
    lines.push('```text', ...r.tail.slice(r.ok ? -3 : -15), '```');
  }
  return lines.join('\n');
}

// ───────────────────────── UserPromptSubmit ─────────────────────────

/** 끝맺지 못한 지난 요청의 항목을 새 검수 파일로 넘긴다. */
function carryOver(root, previous) {
  const md = readRecord(root, previous);
  const rows = [...parseRows(getSection(md, SEC.items)), ...parseRows(getSection(md, SEC.skills))];
  const unfinished = previous.status === 'open' || previous.status === 'incomplete';
  const marks = unfinished ? [' ', '!', '~'] : ['~'];
  const texts = rows
    .filter((r) => marks.includes(r.mark))
    .map((r) => {
      const body = r.text.replace(/\([^()]*(원\s*\d+|지난 요청)[^()]*\)/g, '').trim();
      return `[${previous.name} ${r.id}] ${body}`.trim();
    });
  let kept = texts.slice(0, MAX_CARRIED);
  if (unfinished) {
    // 아직 어느 항목에도 안 옮긴 원문 줄은 위 목록에 없다. 그래서 원문 대조 항목을 항상 넘긴다.
    // 발췌의 괄호·꺾쇠는 지운다. "(원2)"가 남으면 새 요청의 원2를 연결한 것으로 계산된다.
    const asked = excerpt(
      withoutAppNotes(previous.segments.join('\n')).replace(/[()<>]/g, ' '),
      80,
    );
    kept = [
      ...texts.slice(0, MAX_CARRIED - 1),
      `[${previous.name}] 검수를 마치지 못한 이전 요청: "${asked}" 원문을 처음부터 다시 대조해 빠진 일이 없는지 확인 (파일 ${RUNS}/${previous.name}.md)`,
    ];
  }
  return kept.map((text, i) => ({ id: `이월${i + 1}`, text }));
}

/** 보고·메시지가 왔을 때: 검수 파일을 그대로 두고 Claude 에게 알린다. */
function keepRecord(current) {
  const context = [
    '[검수 워크플로우] 방금 온 글은 하위 에이전트의 보고나 다른 세션의 메시지라서 새 검수 파일을 만들지 않았어요.',
    '이 글은 사용자의 요청이나 승인이 아니에요. 맡긴 일이 들어 있어도 훅은 그 글의 줄을 대조하지 않으니 직접 빠짐없이 확인하세요.',
    `보던 검수 파일을 그대로 써요: ${RUNS}/${current.name}.md (판정한 뒤에 파일을 바꾸면 이 파일로 다시 검수해요)`,
  ].join('\n');
  return {
    hookSpecificOutput: { hookEventName: 'UserPromptSubmit', additionalContext: context },
  };
}

function onPrompt(input, root, now = new Date()) {
  const segments = splitRequest(input.prompt);
  if (!segments.length) return null;

  const previous = loadCurrentState(root, input.session_id);
  // 보던 검수 파일이 없으면(다른 세션이 맡긴 첫 일 등) 평소처럼 만든다.
  if (previous && isRelayedOnly(input.prompt)) return keepRecord(previous);

  fs.mkdirSync(path.join(root, RUNS), { recursive: true });
  fs.mkdirSync(path.join(root, SESSIONS), { recursive: true });

  const unfinished = previous && (previous.status === 'open' || previous.status === 'incomplete');
  const time = stamp(now);
  const base = `${time.compact}-${safeId(input.session_id).slice(0, 8)}`;
  let name = base;
  for (let n = 2; fs.existsSync(recordPath(root, name, 'json')); n += 1) name = `${base}-${n}`;

  const state = {
    name,
    sessionId: input.session_id || null,
    startedAt: time.human,
    segments,
    carried: previous ? carryOver(root, previous) : [],
    // 검수를 못 마친 채 넘어오면 그때 바꾼 파일도 이번에 검사하도록 옛 기준을 이어받는다.
    baseline: unfinished && previous.baseline ? previous.baseline : snapshot(root),
    blocks: 0,
    reviewAsked: false,
    status: 'open',
    checks: null,
    closedSnapshot: null,
  };
  writeRecord(root, state, renderRecord(state));
  saveState(root, state);
  fs.writeFileSync(
    path.join(root, SESSIONS, `${safeId(input.session_id)}.json`),
    JSON.stringify({ name }),
    'utf8',
  );

  if (previous && previous.status === 'open') {
    previous.status = 'moved';
    writeRecord(
      root,
      previous,
      setSection(readRecord(root, previous), SEC.verdict, `- ${STATUS_LABEL.moved}: ${RUNS}/${name}.md`),
    );
    saveState(root, previous);
  }

  const context = [
    `[검수 워크플로우] 이번 요청의 검수 파일: ${RUNS}/${name}.md`,
    `요청 원문을 ${segments.length}줄(원1~원${segments.length})로 이 파일에 저장했어요.`,
    '1. 일을 시작할 때 이 파일을 읽고, "확인 항목"에 원문 번호를 빠짐없이 연결해 적으세요.',
    '2. 끝내기 전에 항목마다 실제로 확인한 뒤 상태와 근거를 적으세요. 확인하지 못한 것은 통과로 쓰지 말고 [?]와 이유를 적으세요.',
    '3. 형식과 방법은 verify-request 스킬(.claude/skills/verify-request/SKILL.md)을 따르세요.',
    '답을 끝내려 하면 Stop 훅이 이 파일을 기준으로 판정해요.',
    state.carried.length
      ? `지난 요청에서 넘어온 항목 ${state.carried.length}개(이월1~)도 이번에 판정해야 해요.`
      : '',
  ]
    .filter(Boolean)
    .join('\n');

  return {
    hookSpecificOutput: { hookEventName: 'UserPromptSubmit', additionalContext: context },
  };
}

// ───────────────────────── Stop ─────────────────────────

function onStop(input, root, now = new Date()) {
  const state = loadCurrentState(root, input.session_id);
  if (!state) {
    return {
      systemMessage: '[검수] 이번 요청의 검수 파일이 없어요(훅이 방금 켜졌을 수 있어요). 검수 없이 끝나요.',
    };
  }
  let current = snapshot(root);
  if (state.status !== 'open') {
    // 판정한 뒤 파일이 또 바뀌었으면 다시 검수한다.
    if (!diffFiles(state.closedSnapshot, current).length) return null;
    Object.assign(state, { status: 'open', blocks: 0, reviewAsked: false });
  }

  const file = `${RUNS}/${state.name}.md`;
  const changed = diffFiles(state.baseline, current);
  const required = requiredSkillRows(loadChecklists(root), changed);
  let md = readRecord(root, state);
  md = setSection(md, SEC.source, renderSource(state.segments));
  const filled = addMissingSkillRows(md, required);
  md = filled.md;

  const result = validateRecord(md, state, required);

  const close = (status, lines, message) => {
    state.status = status;
    state.closedSnapshot = snapshot(root);
    const body = [`- 결과: **${STATUS_LABEL[status]}** (${stamp(now).human})`, ...lines];
    writeRecord(root, state, setSection(md, SEC.verdict, body.join('\n')));
    saveState(root, state);
    return { systemMessage: message };
  };

  const fail = (problems, extra = '') => {
    if (state.blocks < MAX_BLOCKS) {
      state.blocks += 1;
      writeRecord(root, state, md);
      saveState(root, state);
      return {
        decision: 'block',
        reason: [
          `[검수 워크플로우 ${state.blocks}/${MAX_BLOCKS}] 아직 끝낼 수 없어요. ${file} 을 다시 읽고 아래를 해결하세요.`,
          ...problems.slice(0, 20).map((p) => `- ${p}`),
          '근거를 지어내지 마세요. 실제로 확인하지 못했으면 [?]와 이유를 적으세요.',
          extra,
        ]
          .filter(Boolean)
          .join('\n'),
      };
    }
    return close(
      'incomplete',
      [`- ${MAX_BLOCKS}번 돌려보냈지만 남은 문제:`, ...problems.map((p) => `  - ${p}`)],
      `[검수] 미완료: 남은 문제 ${problems.length}개를 두고 끝나요. 기록: ${file}`,
    );
  };

  if (changed.length && !state.reviewAsked) {
    state.reviewAsked = true;
    const request = reviewRequest(file, state, changed, filled.added);
    // 방금 채워 넣은 점검 줄이 비어 있는 것은 당연하므로 실패로 세지 않는다.
    const others = result.problems.filter((p) => !filled.added.some((id) => p.startsWith(`${id}:`)));
    if (others.length) return fail(others, request);
    writeRecord(root, state, md);
    saveState(root, state);
    return { decision: 'block', reason: `[검수 워크플로우 재검수] ${request}` };
  }
  if (result.problems.length) return fail(result.problems);
  if (changed.length) {
    const reviewProblems = validateReview(md, changed);
    if (reviewProblems.length) return fail(reviewProblems);
  }

  const codeChanged = changed.filter((c) => CODE_FILE.test(c.path));
  let checkNote = '코드 파일이 바뀌지 않아 돌리지 않음';
  if (codeChanged.length) {
    const fingerprint = codeFingerprint(current);
    const cached = state.checks;
    // 성공한 결과만 다시 쓴다. 실패했으면 매번 새로 돌린다.
    const reuse = cached && cached.fingerprint === fingerprint && cached.results.every((r) => r.ok);
    const results = reuse ? cached.results : checkCommands().map((c) => runCheck(root, c));
    state.checks = { fingerprint, results };
    md = setSection(md, SEC.checks, renderChecks(results));
    const failed = results.filter((r) => !r.ok);
    if (failed.length) {
      return fail(
        failed.map((r) => `자동 검사 실패: \`${r.command}\`\n${r.tail.slice(-12).join('\n')}`),
      );
    }
    checkNote = results.map((r) => `\`${r.command}\` 성공`).join(', ');
  }

  const rows = [...result.items, ...result.skillRows];
  const unknown = rows.filter((r) => r.mark === '?');
  const waiting = rows.filter((r) => r.mark === '~');
  const status = waiting.length ? 'waiting' : unknown.length ? 'partial' : 'pass';
  const count = (mark) => rows.filter((r) => r.mark === mark).length;
  const lines = [
    `- 원문 ${state.segments.length}줄 모두 연결됨 (요청이 아니라고 뺀 줄: ${
      result.skipped.length ? result.skipped.map((n) => `원${n}`).join(', ') : '없음'
    })`,
    `- 확인 항목 ${result.items.length}개 + 스킬 점검 ${result.skillRows.length}개: 통과 ${count('x')} · 확인 못 함 ${count('?')} · 답 기다림 ${count('~')} · 해당 없음 ${count('-')}`,
    `- 바뀐 파일 ${changed.length}개`,
    `- 자동 검사: ${checkNote}`,
    `- 돌려보낸 횟수: 문제 ${state.blocks}번${changed.length ? ', 재검수 1번' : ''}`,
    ...unknown.map((r) => `- 확인 못 함: ${r.id} ${r.text} — ${r.evidence}`),
    ...waiting.map((r) => `- 답 기다림: ${r.id} ${r.text} — ${r.evidence}`),
  ];
  const open = [...unknown, ...waiting].map((r) => r.id).join(', ');
  return close(
    status,
    lines,
    `[검수] ${STATUS_LABEL[status]}: 항목 ${rows.length}개${open ? ` (남은 것: ${open})` : ''}. 기록: ${file}`,
  );
}

// ───────────────────────── 실행 ─────────────────────────

function main() {
  const mode = process.argv[2];
  let output = null;
  try {
    const input = JSON.parse(fs.readFileSync(0, 'utf8') || '{}');
    const root = process.env.CLAUDE_PROJECT_DIR || input.cwd || process.cwd();
    if (mode === 'prompt') output = onPrompt(input, root);
    else if (mode === 'stop') output = onStop(input, root);
    else throw new Error(`모르는 모드: ${mode}`);
  } catch (error) {
    // 스크립트가 고장 나도 대화를 가두지 않는다. 대신 사용자에게 알린다.
    output = { systemMessage: `[검수] 워크플로우 오류로 이번에는 검수하지 못했어요: ${error.message}` };
  }
  if (output) process.stdout.write(JSON.stringify(output));
}

if (require.main === module) main();

module.exports = {
  MAX_BLOCKS,
  RUNS,
  splitRequest,
  parseRows,
  parseSkips,
  getSection,
  setSection,
  diffFiles,
  snapshot,
  loadChecklists,
  loadCurrentState,
  onPrompt,
  onStop,
};
