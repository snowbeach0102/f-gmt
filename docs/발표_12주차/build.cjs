// 12주차 중간발표 장표 2장(이미지)을 만든다.  node docs/발표_12주차/build.cjs
//  - 장표1 = 주제 · 문제,  장표2 = 핵심 가치(모바일 화면 3개) + 15주차 목표
//  - 결과: docs/발표_12주차/장표1_주제와문제.png, 장표2_핵심가치.png (1920x1080)
//  - 모바일 화면은 img/phone1.png, phone2.png, phone3.png (폰에서 찍은 실제 화면)
const fs = require('fs');
const path = require('path');
const { launch, sleep } = require('../../tool/cdp');

const DIR = __dirname;
const W = 1920, H = 1080;

const CSS = `
:root{
  --ink:#1f2a28; --ink2:#3a4745; --muted:#66706d; --line:#e4e0d6; --soft:#f6f5f1; --soft2:#eceae3;
  --brand:#0f766e; --brandBg:#ddefeb; --brandInk:#0a4f49;
  --rest:#94590a; --restBg:#f5e9d2;
  --away:#a8472f; --awayBg:#f6e1da;
}
*{box-sizing:border-box;margin:0;padding:0}
html,body{width:${W}px;height:${H}px;background:#fff;color:var(--ink);font-family:'Malgun Gothic','Segoe UI',sans-serif;-webkit-font-smoothing:antialiased;word-break:keep-all;overflow-wrap:break-word}
.slide{position:relative;width:${W}px;height:${H}px;overflow:hidden;padding:46px 90px 40px;
  background:radial-gradient(1200px 700px at 100% 0%,#e8f3f0 0%,rgba(232,243,240,0) 60%),linear-gradient(#fbfbf9,#f6f5f1);display:flex;flex-direction:column}
.hd{display:flex;justify-content:space-between;align-items:center;font-size:24px;color:var(--muted);font-weight:700}
.hd b{color:var(--brand);letter-spacing:2px;font-weight:800}
.pg{font-size:24px}
h1{font-size:60px;line-height:1.2;font-weight:800;letter-spacing:-1.5px;margin-top:18px}
h1 em{font-style:normal;color:var(--brand)}
.sub{font-size:34px;color:var(--ink2);margin-top:8px;letter-spacing:-.5px}
.sub b{color:var(--brand)}

/* 장표 1 */
.cards{display:flex;gap:36px;margin-top:34px}
.card{flex:1;border-radius:26px;padding:28px 36px 30px;border:2px solid var(--line);background:#fff}
.card.brand{background:var(--brandBg);border-color:#a9d6cf}
.card.away{background:var(--awayBg);border-color:#ebc3b8}
.tag{display:inline-flex;align-items:center;gap:14px;font-size:38px;font-weight:800;letter-spacing:-.5px}
.num{display:inline-flex;align-items:center;justify-content:center;width:54px;height:54px;border-radius:50%;color:#fff;font-size:30px;font-weight:800}
.brand .num{background:var(--brand)} .away .num{background:var(--away)}
.q{font-size:25px;color:var(--muted);margin:8px 0 14px;font-weight:600}
.pt{font-size:34px;line-height:1.38;margin-top:12px;color:var(--ink);letter-spacing:-.4px;padding-left:34px;position:relative}
.pt::before{content:"";position:absolute;left:4px;top:.56em;width:14px;height:14px;border-radius:50%;background:var(--brand)}
.away .pt::before{background:var(--away)}
.pt b{font-weight:800}
.viz{margin-top:30px;background:#fff;border:2px solid var(--line);border-radius:26px;padding:24px 36px 20px;flex:1;display:flex;flex-direction:column;justify-content:center}
.vrow{display:flex;align-items:center;gap:26px;margin:12px 0}
.vlab{width:400px;font-size:29px;font-weight:800;line-height:1.25;flex:none}
.vlab small{display:block;font-size:23px;color:var(--muted);font-weight:600}
.bar{position:relative;flex:1;height:72px;border-radius:16px;background:var(--soft2);overflow:hidden;display:flex}
.lg{display:inline-block;width:20px;height:20px;border-radius:5px;vertical-align:-3px;margin-right:6px}
.bar .seg{height:100%}
.seg.f{background:var(--brand)} .seg.a{background:#e0856c} .seg.g{background:#b9bdb8}
.bar.plain{align-items:center;justify-content:center;font-size:27px;font-weight:700;color:#fff;background:#9aa19e}
.marks{position:relative;height:44px;margin-left:426px;flex:1}
.mk{position:absolute;top:0;transform:translateX(-50%);font-size:25px;font-weight:800;color:var(--away);display:flex;flex-direction:column;align-items:center;line-height:1.1}
.mk i{font-style:normal;font-size:20px}
.cap{font-size:21px;color:var(--muted);text-align:right;margin-top:2px}

/* 장표 2 */
.main{display:flex;gap:48px;margin-top:16px;flex:none;height:584px}
.phones{display:flex;gap:34px;flex:none}
.ph{width:270px;display:flex;flex-direction:column;align-items:center;gap:10px}
.badge{font-size:25px;font-weight:800;color:var(--brandInk);background:var(--brandBg);border:2px solid #a9d6cf;border-radius:99px;padding:2px 20px;letter-spacing:-.3px}
.ph:nth-child(2) .badge{background:var(--restBg);border-color:#e3c48a;color:var(--rest)}
.ph:nth-child(3) .badge{background:#e3ecf6;border-color:#b3c8e2;color:#264b78}
.frame{position:relative;width:270px;height:530px;border-radius:42px;background:#171b1a;padding:9px;box-shadow:0 14px 36px rgba(20,40,36,.28)}
.frame .scr{width:100%;height:100%;border-radius:32px;overflow:hidden;background:#fff;position:relative}
.frame img{display:block;width:100%;height:100%;object-fit:cover;object-position:top center}
.frame .hole{position:absolute;top:14px;left:50%;width:13px;height:13px;margin-left:-6px;border-radius:50%;background:#0b0e0d;z-index:2}
.notes{flex:1;display:flex;flex-direction:column;justify-content:space-between;padding:34px 0 0}
.note{border-left:9px solid var(--brand);padding:2px 0 2px 26px}
.note.n2{border-color:#c98a1b} .note.n3{border-color:#3a6fb0}
.note h3{font-size:36px;font-weight:800;letter-spacing:-.6px}
.note.n1 h3{color:var(--brandInk)} .note.n2 h3{color:var(--rest)} .note.n3 h3{color:#264b78}
.note p{font-size:28px;line-height:1.36;color:var(--ink2);margin-top:5px;letter-spacing:-.4px}
.note p b{color:var(--ink)}
.goal{margin-top:18px;border:2px solid #a9d6cf;background:var(--brandBg);border-radius:26px;padding:16px 30px 18px;flex:1;display:flex;flex-direction:column}
.gt{font-size:31px;font-weight:800;color:var(--brandInk);display:flex;align-items:center;gap:14px}
.gt span{font-size:23px;font-weight:700;color:var(--ink2);background:#fff;border-radius:99px;padding:1px 16px;border:1px solid #a9d6cf}
.gc{display:flex;gap:22px;margin-top:10px;flex:1}
.gb{flex:1;background:#fff;border-radius:18px;padding:12px 20px;border:1px solid #bfe0da}
.gb h4{font-size:26px;font-weight:800;display:flex;align-items:center;gap:10px}
.gb h4 .d{width:16px;height:16px;border-radius:50%;display:inline-block}
.gb p{font-size:24px;line-height:1.36;color:var(--ink2);margin-top:4px;letter-spacing:-.3px}
.gb.ok h4{color:var(--brandInk)} .gb.ok .d{background:var(--brand)}
.gb.todo h4{color:var(--rest)} .gb.todo .d{background:#c98a1b}
.gb.how h4{color:#264b78} .gb.how .d{background:#3a6fb0}
`;

function slide1() {
  return `
<div class="slide" id="s1">
  <div class="hd"><b>12주차 중간발표</b><span>앱프로그래밍기초 · 2026-2</span><span class="pg">1 / 2</span></div>
  <h1><em>집중 회복</em></h1>
  <div class="sub">공부 중 앱을 떠난 <b>'이탈'</b>을 재고, <b>빨리 돌아오도록</b> 돕는 안드로이드 앱</div>

  <div class="cards">
    <div class="card brand">
      <div class="tag"><span class="num">1</span>주제</div>
      <div class="q">누구를 위한 어떤 앱인가?</div>
      <div class="pt"><b>대상</b> · 숏폼 때문에 공부·과제 집중이 자주 끊기는 <b>대학생</b></div>
      <div class="pt"><b>앱</b> · 공부 중 <b>이탈을 자동으로 기록</b>하고, 돌아오도록 돕는 앱</div>
    </div>
    <div class="card away">
      <div class="tag"><span class="num">2</span>문제</div>
      <div class="q">어떤 상황의 어떤 불편인가?</div>
      <div class="pt">총 공부 시간은 보이지만, 집중이 <b>언제 · 몇 번 · 왜</b> 깨졌는지는 모른다</div>
      <div class="pt">다른 앱을 열면 무의식적으로 계속 보게 되어, <b>돌아오기가 늦어진다</b></div>
    </div>
  </div>

  <div class="viz">
    <div class="vrow"><div class="vlab">지금 보이는 것<small>총 공부 시간뿐</small></div>
      <div class="bar plain">총 공부 1시간 — 어디서 끊겼는지는 알 수 없음</div></div>
    <div class="vrow"><div class="vlab" style="color:var(--brandInk)">집중 회복이 보여 주는 것<small>끊긴 지점과 돌아온 시점</small></div>
      <div class="bar">
        <div class="seg f" style="width:21%"></div><div class="seg a" style="width:7%"></div>
        <div class="seg f" style="width:20%"></div><div class="seg a" style="width:11%"></div>
        <div class="seg f" style="width:13%"></div><div class="seg a" style="width:5%"></div>
        <div class="seg f" style="width:23%"></div>
      </div></div>
    <div class="marks">
      <div class="mk" style="left:24.5%">▲<span>언제</span></div>
      <div class="mk" style="left:55%">▲<span>왜</span></div>
      <div class="mk" style="left:76.5%">▲<span>얼마나 걸려 돌아왔나</span></div>
    </div>
    <div class="cap"><i class="lg" style="background:var(--brand)"></i>집중 &nbsp;&nbsp; <i class="lg" style="background:#e0856c"></i>이탈 &nbsp;·&nbsp; 개념도 (실제 기록이 아님)</div>
  </div>
</div>`;
}

function slide2() {
  return `
<div class="slide" id="s2">
  <div class="hd"><b>12주차 중간발표</b><span>앱프로그래밍기초 · 2026-2</span><span class="pg">2 / 2</span></div>
  <h1>핵심 가치 — 내 집중이 <em>언제 · 왜</em> 깨지는지 알고, <em>더 빨리</em> 돌아온다</h1>

  <div class="main">
    <div class="phones">
      <div class="ph"><span class="badge">1 이탈 기록</span><div class="frame"><div class="hole"></div><div class="scr"><img src="img/phone1.png"></div></div></div>
      <div class="ph"><span class="badge">2 복귀 미션</span><div class="frame"><div class="hole"></div><div class="scr"><img src="img/phone2.png"></div></div></div>
      <div class="ph"><span class="badge">3 회복 확인</span><div class="frame"><div class="hole"></div><div class="scr"><img src="img/phone3.png"></div></div></div>
    </div>
    <div class="notes">
      <div class="note n1"><h3>1 · 이탈 기록</h3><p>앱을 떠난 시각과 돌아온 시각을 <b>자동으로 기록</b>하고,<br>돌아오면 이유를 고른다<br>→ <b>언제 · 왜</b></p></div>
      <div class="note n2"><h3>2 · 복귀 미션</h3><p>3분 넘게 나가 있으면 앱이 앞으로 와서<br><b>'이번에 할 일'을 따라 쓰게</b> 한다<br>→ 의식적으로 돌아옴</p></div>
      <div class="note n3"><h3>3 · 회복 확인</h3><p><b>평균 이탈 시간</b>과 <b>복귀 후 집중 구간</b>을 보여 준다<br>→ 얼마나 빨리 돌아오나</p></div>
    </div>
  </div>

  <div class="goal">
    <div class="gt">15주차 목표 <span>최종 발표에서 보여 줄 성과</span></div>
    <div class="gc">
      <div class="gb ok"><h4><i class="d"></i>구현한 부분</h4><p>타이머 · 이탈 감지 · 이유 선택 · 요약 · 알림 · 복귀 미션<br>(폰 1대에서 확인)</p></div>
      <div class="gb todo"><h4><i class="d"></i>남은 부분</h4><p>Spring Boot API · RDS 저장·조회(고정 데모 사용자)<br>서버 계산 통계 · Seed 데이터</p></div>
      <div class="gb how"><h4><i class="d"></i>확인 방법</h4><p>폰에서 공부 → 이탈 → 복귀를 시연하고,<br>서버에 저장된 기록을 조회해 보여 줌</p></div>
    </div>
  </div>
</div>`;
}

function html(which) {
  const body = which === 1 ? slide1() : slide2();
  return `<!doctype html><html lang="ko"><head><meta charset="utf-8"><style>${CSS}</style></head><body>${body}</body></html>`;
}

(async () => {
  const out = [
    ['slide1.html', 1, '장표1_주제와문제.png'],
    ['slide2.html', 2, '장표2_핵심가치.png'],
  ];
  for (const [f, n] of out) fs.writeFileSync(path.join(DIR, f), html(n));
  const page = await launch({ width: W, height: H, scale: 1, port: 9500 + Math.floor(Math.random() * 90) });
  try {
    await page.setViewport(W, H, 1);
    for (const [f, , png] of out) {
      await page.goto('file:///' + path.join(DIR, f).replace(/\\/g, '/'));
      for (let i = 0; i < 40; i++) { await sleep(200); if (await page.ev("return document.readyState === 'complete'")) break; }
      await sleep(600);
      const r = await page.ev(`
        const s=document.querySelector('.slide'); const r=s.getBoundingClientRect();
        // 넘침 검사: 슬라이드 안에서 자식이 슬라이드 밖으로 나가는지
        const bad=[]; s.querySelectorAll('*').forEach(e=>{ const b=e.getBoundingClientRect(); if(b.width&&(b.right>r.right+1||b.bottom>r.bottom+1||b.left<r.left-1)) bad.push(e.className+':'+Math.round(b.right)+','+Math.round(b.bottom)); });
        const over=[...s.querySelectorAll('*')].filter(e=>e.scrollWidth>e.clientWidth+1&&getComputedStyle(e).overflow!=='visible').map(e=>e.className);
        return JSON.stringify({sh:s.scrollHeight,sw:s.scrollWidth,bad:bad.slice(0,8),over:over.slice(0,5)});`);
      console.log(f, r);
      await page.shot(path.join(DIR, out.find((o) => o[0] === f)[2]), { clip: { x: 0, y: 0, width: W, height: H } });
    }
  } finally { await page.close(); }
  console.log('done');
})().catch((e) => { console.error(e); process.exit(1); });
