// node docs/pdf/v1.1/build.cjs  → docs/pdf/v1.1/prd.html
const fs = require('fs');
const path = require('path');
const lib = require('./lib.cjs');
require('./pages.cjs');
fs.writeFileSync(
  path.join(__dirname, 'prd.html'),
  lib.render('집중 회복 · PRD v1.1', '집중 회복 · PRD v1.1 · 2026-11-16 · 교수님 피드백 대기', '집중 회복 PRD v1.1'),
);
console.log('pages', lib.PAGES.length);
