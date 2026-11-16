// node check.cjs [쪽번호,...]  → 쪽마다 넘침 검사 + 미리보기 PNG (prev/pN.png)
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');
const { launch, sleep } = require('../../../tool/cdp.js');
(async () => {
  const want = (process.argv[2] || '').split(',').filter(Boolean).map(Number);
  fs.mkdirSync(path.join(__dirname, 'prev'), { recursive: true });
  const page = await launch({ width: 794, height: 1123, scale: 1.3, port: 9900 + Math.floor(Math.random() * 90) });
  try {
    await page.goto(pathToFileURL(path.join(__dirname, process.argv[3] || 'prd.html')).href);
    await sleep(2500);
    const info = JSON.parse(await page.ev(`return JSON.stringify([...document.querySelectorAll('.page')].map((p,i)=>{const b=p.querySelector('.body'); const r=p.getBoundingClientRect(); return {i:i+1, top:r.top+scrollY, h:r.height, bodyOver:b.scrollHeight-b.clientHeight, pageOver:p.scrollHeight-p.clientHeight, wOver:p.scrollWidth-p.clientWidth, bodyW:b.scrollWidth-b.clientWidth}}))`));
    for (const r of info) console.log(`p${r.i}`, r.bodyOver > 1 || r.pageOver > 1 || r.wOver > 1 || r.bodyW > 1 ? `넘침! 세로 body ${r.bodyOver}px page ${r.pageOver}px / 가로 page ${r.wOver}px body ${r.bodyW}px` : 'ok');
    for (const r of info) {
      if (want.length && !want.includes(r.i)) continue;
      const res = await page.send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true, clip: { x: 0, y: r.top, width: 794, height: r.h, scale: 1.3 } });
      fs.writeFileSync(path.join(__dirname, 'prev', `p${r.i}.png`), Buffer.from(res.data, 'base64'));
    }
  } finally { await page.close(); }
})().catch((e) => { console.error(e); process.exit(1); });
