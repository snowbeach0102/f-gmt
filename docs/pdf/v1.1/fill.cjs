const path = require('path'); const { pathToFileURL } = require('url');
const { launch, sleep } = require('../../../tool/cdp.js');
(async () => {
  const page = await launch({ width: 794, height: 1123, scale: 1, port: 9800 + Math.floor(Math.random() * 90) });
  try {
    await page.goto(pathToFileURL(path.join(process.argv[2] ? path.dirname(process.argv[2]) : __dirname, path.basename(process.argv[2] || 'prd.html'))).href);
    await sleep(2000);
    console.log(await page.ev(`return [...document.querySelectorAll('.page')].map((p,i)=>{const b=p.querySelector('.body');const br=b.getBoundingClientRect();let mx=br.top;for(const c of b.children){const r=c.getBoundingClientRect();mx=Math.max(mx,r.bottom);}return 'p'+(i+1)+' 빈 '+Math.round((br.bottom-mx)/br.height*100)+'%';}).join(' · ')`));
  } finally { await page.close(); }
})().catch((e) => { console.error(e); process.exit(1); });
