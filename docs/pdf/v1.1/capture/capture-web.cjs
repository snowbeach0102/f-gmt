// PDF 용 앱 화면 캡처: 실제 앱(flutter build web)을 Edge(headless)에서 실행하고 직접 눌러서 찍는다.
//
//   flutter build web --release                                  (저장소 루트에서)
//   flutter test tool/capture_seed_test.dart                     (예시 기록 seed.json 만들기)
//   node docs/pdf/v1.1/capture/capture-web.cjs [장면,...]        (예: s01,s03)
//
// - 앱 코드는 그대로다. 달라지는 것은 두 가지뿐이다:
//   ① 브라우저의 시계를 "2026-11-16 21:30"에서 시작하게 하고, 공부 시간이 흐른 것처럼 앞으로 당긴다(Date 덮어쓰기).
//   ② 기록은 seed.json(예시 기록)을 브라우저 저장소(localStorage)에 미리 넣어 둔다.
// - 안드로이드 전용 기능(알림·미션·화면 꺼짐 신호)은 웹에서 안 돌아간다. 그 화면은 tool/screenshots_nudge_test.dart 가 그린다.
const fs = require('fs');
const path = require('path');
const http = require('http');
const { launch, sleep } = require('../../../../tool/cdp.js');

const ROOT = path.resolve(__dirname, '../../../..');
const WEB = path.join(ROOT, 'build', 'web');
const OUT = path.resolve(__dirname, '..', 'img');
const SEED = JSON.parse(fs.readFileSync(path.join(__dirname, 'seed.json'), 'utf8'));
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.otf': 'font/otf', '.ttf': 'font/ttf', '.css': 'text/css', '.ico': 'image/x-icon', '.map': 'application/json' };
const want = (process.argv[2] || '').split(',').filter(Boolean);
const PORT = 8790 + Math.floor(Math.random() * 50);

function serve() {
  return new Promise((res) => {
    const srv = http.createServer((req, rsp) => {
      let p = decodeURIComponent(req.url.split('?')[0]);
      if (p === '/') p = '/index.html';
      const f = path.join(WEB, p);
      if (!f.startsWith(WEB) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { rsp.writeHead(404); return rsp.end(); }
      rsp.writeHead(200, { 'Content-Type': MIME[path.extname(f)] || 'application/octet-stream' });
      fs.createReadStream(f).pipe(rsp);
    }).listen(PORT, '127.0.0.1', () => res(srv));
  });
}

// 페이지가 열리기 전에 넣는 글: 시계 덮어쓰기 + 예시 기록 넣기
const bootScript = (seed) => `
(function(){
  const R = Date;
  const target = new R(2026, 10, 16, 21, 30, 0).getTime();
  window.__off = target - R.now();
  class F extends R {
    constructor(...a){ if (a.length === 0) super(R.now() + window.__off); else super(...a); }
    static now(){ return R.now() + window.__off; }
  }
  window.Date = F;
  window.__adv = (sec) => { window.__off += sec * 1000; };
  ${seed ? `const S = ${JSON.stringify(SEED)}; for (const k in S) localStorage.setItem('flutter.' + k, JSON.stringify(S[k]));` : ''}
  let vis = 'visible';
  Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => vis });
  Object.defineProperty(document, 'hidden', { configurable: true, get: () => vis === 'hidden' });
  window.__setVis = (v) => { vis = v; document.dispatchEvent(new Event('visibilitychange')); window.dispatchEvent(new Event(v === 'hidden' ? 'blur' : 'focus')); };
})();`;

async function session({ seed = true, height = 780, dark = false } = {}) {
  const page = await launch({ width: 360, height, scale: 2, port: 9400 + Math.floor(Math.random() * 400) });
  await page.send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: dark ? 'dark' : 'light' }] });
  await page.send('Page.addScriptToEvaluateOnNewDocument', { source: bootScript(seed) });
  await page.goto(`http://127.0.0.1:${PORT}/`);
  // 앱이 그려질 때까지 기다린다
  for (let i = 0; i < 60; i++) {
    await sleep(500);
    if (await page.ev(`return !!document.querySelector('flutter-view, flt-glass-pane')`)) break;
  }
  await sleep(2500);
  // 접근성(semantics)을 켜서 글자로 버튼을 찾는다
  await page.ev(`const b = document.querySelector('flt-semantics-placeholder'); if (b) { b.click(); } return !!b;`);
  await sleep(1200);
  return page;
}

// 글자가 들어 있는 접근성 요소의 가운데 좌표
async function where(page, text, nth = 0) {
  return page.ev(`
    const all = [...document.querySelectorAll('flt-semantics')].filter(e => {
      const t = (e.getAttribute('aria-label') || '') + ' ' + (e.textContent || '');
      return t.includes(${JSON.stringify(text)}) && e.getBoundingClientRect().width > 0;
    });
    // 안쪽 요소가 아니라 가장 작은(구체적인) 것을 고른다
    all.sort((a, b) => a.getBoundingClientRect().width * a.getBoundingClientRect().height - b.getBoundingClientRect().width * b.getBoundingClientRect().height);
    const e = all[${nth}];
    if (!e) return null;
    const r = e.getBoundingClientRect();
    return { x: r.x + r.width / 2, y: r.y + r.height / 2 };`);
}
async function tapAt(page, x, y) {
  await page.send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
  await page.send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', clickCount: 1 });
  await sleep(60);
  await page.send('Input.dispatchMouseEvent', { type: 'mouseReleased', x, y, button: 'left', clickCount: 1 });
  await sleep(500);
}
async function tap(page, text, nth = 0) {
  const p = await where(page, text, nth);
  if (!p) throw new Error('못 찾음: ' + text);
  await tapAt(page, p.x, p.y);
}
async function type(page, text) {
  await page.send('Input.insertText', { text });
  await sleep(400);
}
async function shot(page, name) {
  fs.mkdirSync(OUT, { recursive: true });
  const r = await page.send('Page.captureScreenshot', { format: 'png', fromSurface: true });
  fs.writeFileSync(path.join(OUT, name + '.png'), Buffer.from(r.data, 'base64'));
  console.log('찍음', name);
}
async function resize(page, h) { await page.setViewport(360, h, 2); await sleep(900); }
const texts = (page) => page.ev(`return [...document.querySelectorAll('flt-semantics')].map(e => (e.getAttribute('aria-label') || '') + '|' + (e.textContent || '').slice(0, 40)).filter(s => s.length > 1).slice(0, 80)`);

const H = 840; // 한 화면 캡처의 높이(CSS px)
const nav = async (page, i, h = H) => tapAt(page, [60, 180, 300][i], h - 30); // 하단 탭: 0 타이머, 1 기록, 2 통계
const gear = (page) => tapAt(page, 337, 30);
const mid = (page, h = H) => resize(page, h);

const scenes = {
  // ── 한 번의 공부 흐름: 시작 전 → 이번에 할 일 → 진행 중 → 이탈 → 이유 → 휴식 → 종료 요약
  async flow(page) {
    await mid(page);
    await shot(page, 'w01_timer_idle');
    await tapAt(page, 180, 575); // "이번에 할 일" 입력칸
    await type(page, '이차함수 꼭짓점 문제 5개 풀기');
    await shot(page, 'w02_goaltext');
    await tap(page, '공부 시작');
    await page.ev(`window.__adv(240)`); await sleep(700);
    await shot(page, 'w03_running');
    await page.ev(`window.__setVis('hidden')`); await sleep(500);
    await page.ev(`window.__adv(150)`); await sleep(500);
    await page.ev(`window.__setVis('visible')`); await sleep(1600);
    await shot(page, 'w04_reason_sheet');
    await tap(page, '숏폼·SNS'); await sleep(900);
    await page.ev(`window.__adv(500)`); await sleep(700);
    await shot(page, 'w05_after_reason');
    await resize(page, 1500); await sleep(500);
    await shot(page, 'w05b_log_list'); // 이탈 기록 목록과 집계 카드까지 보이는 긴 화면
    await resize(page, H); await sleep(500);
    await tap(page, '휴식 시작'); await page.ev(`window.__adv(120)`); await sleep(900);
    await shot(page, 'w06_break');
    await tap(page, '휴식 끝'); await sleep(600);
    await page.ev(`window.__adv(300)`); await sleep(700);
    await tap(page, '종료'); await sleep(900);
    await shot(page, 'w07_end_confirm');
  },
  // 요약 창(종료 확인 뒤)
  async summary(page) {
    await mid(page);
    await tap(page, '공부 시작');
    await page.ev(`window.__adv(300)`); await sleep(500);
    await page.ev(`window.__setVis('hidden')`); await sleep(400);
    await page.ev(`window.__adv(210)`); await sleep(400);
    await page.ev(`window.__setVis('visible')`); await sleep(1500);
    await tap(page, '숏폼·SNS'); await sleep(900);
    await page.ev(`window.__adv(600)`); await sleep(600);
    await page.ev(`window.__setVis('hidden')`); await sleep(400);
    await page.ev(`window.__adv(95)`); await sleep(400);
    await page.ev(`window.__setVis('visible')`); await sleep(1500);
    await tap(page, '막혀서 딴짓'); await sleep(900);
    await page.ev(`window.__adv(475)`); await sleep(600); // 포모도로 25분이 차서 자동 휴식이 3분쯤 이어진 상태
    await tap(page, '종료'); await sleep(900);
    await shot(page, 'w07b_end_dialog');
    // 확인 창의 "종료" 버튼: 화면 아래쪽에 있는 것
    const ps = await page.ev(`return [...document.querySelectorAll('flt-semantics')].filter(e => (e.getAttribute('aria-label')||e.textContent||'').trim()==='종료').map(e => { const r=e.getBoundingClientRect(); return {x:r.x+r.width/2,y:r.y+r.height/2}; })`);
    const last = ps.sort((a, b) => b.y - a.y)[0];
    await tapAt(page, last.x, last.y); await sleep(1200);
    await resize(page, 1000); await sleep(800);
    await shot(page, 'w08_summary');
  },
  // ── 탭 화면 (예시 기록)
  async records(page) {
    await mid(page, 1100);
    await nav(page, 1, 1100); await sleep(800);
    await shot(page, 'w10_records');
    await tap(page, '질문 메모'); await sleep(800);
    await shot(page, 'w11_memos');
    await tap(page, '공부 기록'); await sleep(500);
    await tap(page, '18:30'); await sleep(900);
    await resize(page, 1500); await sleep(700);
    await shot(page, 'w12_detail');
  },
  async stats(page) {
    await mid(page, 1500);
    await nav(page, 2, 1500); await sleep(900);
    await shot(page, 'w13_stats_week');
    await tap(page, '최근 30일'); await sleep(800);
    await shot(page, 'w14_stats_month');
    await tap(page, '오늘'); await sleep(800);
    await shot(page, 'w15_stats_today');
  },
  async settings(page) {
    await mid(page, 1500);
    await gear(page); await sleep(900);
    await shot(page, 'w16_settings');
  },
  async empty(page) {
    await mid(page, 800);
    await nav(page, 1, 800); await sleep(700);
    await shot(page, 'w17_records_empty');
    await nav(page, 2, 800); await sleep(700);
    await shot(page, 'w18_stats_empty');
  },
};
const unseeded = new Set(['empty']);
const darkScenes = new Set(['dark']);
scenes.dark = async (page) => {
  await mid(page);
  await tap(page, '공부 시작');
  await page.ev(`window.__adv(500)`); await sleep(800);
  await shot(page, 'w20_dark_timer');
  await resize(page, 1500);
  await nav(page, 2, 1500); await sleep(900);
  await shot(page, 'w21_dark_stats');
};

(async () => {
  const srv = await serve();
  let failed = 0;
  try {
    for (const [id, fn] of Object.entries(scenes)) {
      if (want.length && !want.includes(id)) continue;
      const page = await session({ seed: !unseeded.has(id), dark: darkScenes.has(id) });
      try { await fn(page); } catch (e) { failed++; console.error(id, '실패:', e.message); try { console.log(JSON.stringify(await texts(page))); await shot(page, 'debug_' + id); } catch (_) { /* */ } }
      await page.close();
    }
  } finally { srv.close(); }
  process.exit(failed ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
