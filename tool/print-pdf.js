// node print-pdf.js 입력.html 출력.pdf  → Edge(CDP)로 인쇄. CSS @page 크기 · 쪽 번호 상자를 그대로 써요
const fs = require('fs');
const path = require('path');
const { launch, sleep } = require('./cdp');
(async () => {
  const inp = path.resolve(process.argv[2]), out = path.resolve(process.argv[3]);
  const page = await launch({ width: 1200, height: 900, scale: 1, port: 9900 + Math.floor(Math.random() * 90) });
  try {
    await page.goto('file:///' + inp.replace(/\\/g, '/'));
    for (let i = 0; i < 60; i++) { await sleep(250); if (await page.ev("return document.readyState === 'complete'")) break; }
    await sleep(1200);
    const r = await page.send('Page.printToPDF', { preferCSSPageSize: true, printBackground: true, displayHeaderFooter: false, marginTop: 0, marginBottom: 0, marginLeft: 0, marginRight: 0 });
    fs.writeFileSync(out, Buffer.from(r.data, 'base64'));
    console.log('PDF', out, fs.statSync(out).size, 'bytes');
  } finally { await page.close(); }
})().catch((e) => { console.error(e); process.exit(1); });
