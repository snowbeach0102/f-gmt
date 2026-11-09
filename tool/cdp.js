// 최소 CDP 드라이버: Edge(headless)를 띄우고 페이지를 조작 · 스크린샷
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function launch({ width = 390, height = 844, scale = 2, port = 9333 } = {}) {
  const userDir = fs.mkdtempSync(path.join(os.tmpdir(), 'sb-edge-'));
  const proc = spawn(EDGE, ['--headless=new', '--disable-gpu', `--remote-debugging-port=${port}`, `--user-data-dir=${userDir}`, '--hide-scrollbars', '--no-first-run', '--disable-extensions', `--window-size=${width},${height}`, 'about:blank'], { stdio: 'ignore' });
  let info = null;
  for (let i = 0; i < 60 && !info; i++) {
    try { info = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json(); } catch (e) { await sleep(250); }
  }
  if (!info) throw new Error('Edge 디버그 포트에 연결하지 못했어요');
  const target = info.find((t) => t.type === 'page') || info[0];
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
  let id = 0; const pending = new Map(); const events = [];
  ws.onmessage = (m) => {
    const d = JSON.parse(m.data);
    if (d.id && pending.has(d.id)) { const { res, rej } = pending.get(d.id); pending.delete(d.id); d.error ? rej(new Error(JSON.stringify(d.error))) : res(d.result); }
    else if (d.method) events.push(d);
  };
  const send = (method, params = {}) => new Promise((res, rej) => { const i = ++id; pending.set(i, { res, rej }); ws.send(JSON.stringify({ id: i, method, params })); });
  await send('Page.enable'); await send('Runtime.enable');
  const setViewport = (w, h, s = scale) => send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: s, mobile: true });
  await setViewport(width, height);
  await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  const page = {
    send, sleep, setViewport,
    async goto(url) { await send('Page.navigate', { url }); await sleep(300); },
    /** 페이지 안에서 식을 실행 (await 가능) */
    async ev(expr) {
      const r = await send('Runtime.evaluate', { expression: `(async()=>{ ${expr} })()`, awaitPromise: true, returnByValue: true });
      if (r.exceptionDetails) throw new Error('ev 오류: ' + (r.exceptionDetails.exception && r.exceptionDetails.exception.description || r.exceptionDetails.text) + '\n식: ' + expr.slice(0, 200));
      return r.result.value;
    },
    async shot(file, { clip } = {}) {
      const params = { format: 'png', fromSurface: true };
      if (clip) params.clip = { ...clip, scale: 1 };
      const r = await send('Page.captureScreenshot', params);
      fs.writeFileSync(file, Buffer.from(r.data, 'base64'));
    },
    async close() { try { await send('Browser.close'); } catch (e) { /* 이미 닫힘 */ } try { ws.close(); } catch (e) { /* */ } proc.kill(); },
  };
  return page;
}
module.exports = { launch, sleep };
