// PRD v1.1 PDF 공통 스타일 · 도우미. 양식은 MetaCheck PRD PDF(그림 많이 · 카드 · 칩 · 쪽 머리/꼬리)를 따르고,
// 색은 앱 색(청록 · 오프화이트)을 쓴다. 색 값은 lib/ui/app_theme.dart 와 같다.
const CSS = `
:root{
  --ink:#1f2a28; --ink2:#3a4745; --muted:#66706d; --line:#e4e0d6; --soft:#f6f5f1; --soft2:#eceae3;
  --brand:#0f766e; --brandBg:#ddefeb; --brandInk:#0a4f49;
  --rest:#94590a; --restBg:#f5e9d2;
  --away:#a8472f; --awayBg:#f6e1da;
  --gray:#66706d; --grayBg:#eceae3;
}
@page { size: 210mm 297mm; margin: 0; }
*{box-sizing:border-box;margin:0;padding:0}
html,body{background:#fff;color:var(--ink);font-family:'Malgun Gothic','Segoe UI',sans-serif;font-size:12.5px;line-height:1.5;-webkit-print-color-adjust:exact;print-color-adjust:exact}
.page{width:210mm;height:297mm;padding:11mm 13mm 9mm;display:flex;flex-direction:column;page-break-after:always;break-after:page;overflow:hidden;position:relative;background:#fff}
.page:last-child{page-break-after:auto;break-after:auto}
.ph{display:flex;justify-content:space-between;align-items:center;font-size:10px;color:var(--muted);border-bottom:1px solid var(--line);padding-bottom:5px;margin-bottom:10px}
.ph b{color:var(--brand);font-weight:800;letter-spacing:.2px}
.pf{margin-top:auto;display:flex;justify-content:space-between;font-size:9.5px;color:var(--muted);padding-top:5px;border-top:1px solid var(--line)}
.body,.body>*,.row>*{min-width:0}
.body{flex:1;min-height:0;display:flex;flex-direction:column;gap:9px}
h1{font-size:23px;line-height:1.3;font-weight:800;letter-spacing:-.4px}
h2{font-size:13.5px;font-weight:800;letter-spacing:-.2px}
h3{font-size:12px;font-weight:800}
.small{font-size:11.6px;color:var(--muted)}
.muted{color:var(--muted)}
b,strong{font-weight:800}
code{font-family:Consolas,'Malgun Gothic',monospace;font-size:10.4px;background:#eef0ec;padding:0 4px;border-radius:4px}
.row{display:flex;gap:9px}
.col{display:flex;flex-direction:column;gap:7px}
.grow{flex:1;min-width:0}
.center{text-align:center}
.ctr{display:flex;align-items:center;justify-content:center}
.wrap{flex-wrap:wrap}

/* 칩 · 상태 */
.chip{display:inline-flex;align-items:center;gap:3px;font-size:10.6px;font-weight:800;padding:1px 8px;border-radius:99px;background:var(--soft2);color:var(--ink2);white-space:nowrap}
.tg{display:inline-flex;align-items:center;font-size:10.6px;font-weight:800;padding:1px 8px;border-radius:99px;white-space:nowrap;border:1px solid}
.tg.ok{background:var(--brandBg);color:var(--brandInk);border-color:#8fcfc6}
.tg.warn{background:var(--restBg);color:var(--rest);border-color:#e3c48a}
.tg.no{background:var(--grayBg);color:var(--gray);border-color:#cfcabd}
.tg.bad{background:var(--awayBg);color:var(--away);border-color:#e3aa9b}
.tg.test{background:#fff;color:var(--brand);border-color:#8fcfc6}

/* 카드 · 콜아웃 */
.card{border:1px solid var(--line);border-radius:12px;padding:9px 12px;background:#fff}
.card.soft{background:var(--soft)}
.card.brand{background:var(--brandBg);border-color:#a9d6cf}
.card.rest{background:var(--restBg);border-color:#e8d2a6}
.card.away{background:var(--awayBg);border-color:#ebc3b8}
.ct{display:flex;align-items:center;gap:6px;font-weight:800;font-size:13px;margin-bottom:4px}
.callout{border-left:4px solid var(--brand);background:var(--brandBg);border-radius:0 10px 10px 0;padding:8px 12px;font-size:12px}
.callout.warn{border-color:var(--rest);background:var(--restBg)}
.callout.gray{border-color:#94a3a0;background:var(--soft2)}
.callout b.t{display:block;margin-bottom:2px}
ul.l{padding-left:15px} ul.l li{margin:2px 0}
.dot{display:inline-block;width:8px;height:8px;border-radius:50%;margin-right:5px;vertical-align:1px}

/* 표 */
table.t{border-collapse:separate;border-spacing:0;width:100%;font-size:12px;border:1px solid var(--line);border-radius:10px;overflow:hidden}
table.t th{background:var(--soft2);text-align:left;font-weight:800;padding:5px 8px;color:var(--ink2);border-bottom:1px solid var(--line)}
table.t td{padding:5px 8px;border-bottom:1px solid var(--line);vertical-align:top}
table.t tr:last-child td{border-bottom:0}
table.t td.c,table.t th.c{text-align:center;white-space:nowrap}

/* 앱 화면 */
figure.ph-app{display:flex;flex-direction:column;align-items:center;gap:4px}
figure.ph-app .shot{border-radius:14px;border:1.5px solid #cdd3cf;box-shadow:0 3px 10px rgba(31,42,40,.14);overflow:hidden;background:#fff}
figure.ph-app img{display:block;width:100%}
figure.ph-app figcaption{font-size:10.4px;font-weight:700;color:var(--ink2);text-align:center;line-height:1.3}
.num{display:inline-flex;align-items:center;justify-content:center;width:18px;height:18px;border-radius:50%;background:var(--ink);color:#fff;font-size:10.5px;font-weight:800;flex:0 0 auto}
.num.b{background:var(--brand)} .num.r{background:var(--rest)} .num.a{background:var(--away)}

/* 이유 알약 */
.pill{display:inline-flex;align-items:center;gap:4px;font-size:11px;font-weight:800;padding:2px 10px;border-radius:99px;border:1.5px solid}
.pill.fix{color:var(--away);background:var(--awayBg);border-color:#e3aa9b}
.pill.exc{color:var(--gray);background:var(--grayBg);border-color:#cfcabd}
.pill.und{color:var(--rest);background:var(--restBg);border-color:#e3c48a}

/* 흐름(가로) */
.flow{display:flex;align-items:stretch;gap:0}
.flow .st{flex:1;border:1.5px solid var(--line);border-radius:10px;padding:7px 8px;background:#fff;font-size:11.5px;line-height:1.4}
.flow .st b{display:block;font-size:12.2px;margin-bottom:2px}
.flow .ar{flex:0 0 16px;display:flex;align-items:center;justify-content:center;color:#9aa5a2;font-size:15px;font-weight:900}
.flow .st.b{border-color:#a9d6cf;background:var(--brandBg)} .flow .st.r{border-color:#e8d2a6;background:var(--restBg)} .flow .st.a{border-color:#ebc3b8;background:var(--awayBg)} .flow .st.g{border-color:#d8d4c8;background:var(--soft)}

/* 막대 */
.bar{height:14px;border-radius:7px;background:var(--soft2);overflow:hidden;display:flex}
.bar i{display:block;height:100%}
.hl{background:linear-gradient(transparent 58%,#f2dc9d 58%);padding:0 1px}
.x{color:var(--away);font-weight:800} .okc{color:var(--brand);font-weight:800}

/* 알림 그림 (안드로이드 알림 모양을 HTML 로 그린 그림, 캡처 아님) */
.noti{border:1px solid #d4d7d5;border-radius:14px;background:#f4f5f4;padding:8px 11px;font-size:11.5px;box-shadow:0 2px 6px rgba(31,42,40,.10)}
.noti .nh{display:flex;align-items:center;gap:5px;font-size:9.6px;color:var(--muted);margin-bottom:2px}
.noti .nh i{display:inline-flex;width:13px;height:13px;border-radius:4px;background:var(--brand);color:#fff;font-style:normal;font-size:8.5px;font-weight:800;align-items:center;justify-content:center}
.noti b.nt{display:block;font-size:11.6px}
`;

const phone = (img, cap, w = 100) => `<figure class="ph-app" style="width:${w}px"><div class="shot"><img src="img/${img}"></div>${cap ? `<figcaption>${cap}</figcaption>` : ''}</figure>`;
// 캡처의 일부만: 원본(폭 720)의 위에서 y0 ~ y1 픽셀을 폭 w 로 줄여서
const crop = (img, y0, y1, w, cap = '', x0 = 0, x1 = 720) => {
  const s = w / (x1 - x0);
  return `<figure class="ph-app" style="width:${w}px"><div class="shot" style="width:${w}px;height:${Math.round((y1 - y0) * s)}px;position:relative"><img src="img/${img}" style="position:absolute;width:${Math.round(720 * s)}px;max-width:none;left:${-Math.round(x0 * s)}px;top:${-Math.round(y0 * s)}px"></div>${cap ? `<figcaption>${cap}</figcaption>` : ''}</figure>`;
};
const callout = (kind, title, body) => `<div class="callout ${kind}">${title ? `<b class="t">${title}</b>` : ''}${body}</div>`;
const tg = (kind, text) => `<span class="tg ${kind}">${text}</span>`;

const PAGES = [];
const page = (sec, inner) => PAGES.push({ sec, inner });
const cover = (inner) => PAGES.push({ sec: '', inner, cover: true });
const render = (title, foot, docTitle) => {
  const N = PAGES.length;
  const sections = PAGES.map((p, i) => `
<section class="page" id="p${i + 1}">
  ${p.cover ? '' : `<div class="ph"><span><b>${p.sec}</b></span><span>${title}</span></div>`}
  <div class="body">${p.inner}</div>
  <div class="pf"><span>${foot}</span><span>${i + 1} / ${N}</span></div>
</section>`).join('\n');
  return `<!doctype html><html lang="ko"><head><meta charset="utf-8"><title>${docTitle}</title><style>${CSS}</style></head><body>${sections}</body></html>`;
};
module.exports = { CSS, phone, crop, callout, tg, page, cover, render, PAGES };
