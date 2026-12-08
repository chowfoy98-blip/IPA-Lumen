// 括号配平检查（忽略字符串字面量内的括号）
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const files = [];
(function walk(dir) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p);
    else if (e.name.endsWith('.swift')) files.push(p);
  }
})(root);

let bad = 0;
for (const f of files) {
  let src = fs.readFileSync(f, 'utf8');
  // 去掉字符串字面量与注释，避免里面的括号干扰统计
  src = src
    .replace(/"""[\s\S]*?"""/g, '""')
    .replace(/"(?:\\.|[^"\\])*"/g, '""')
    .replace(/\/\/[^\n]*/g, '')
    .replace(/\/\*[\s\S]*?\*\//g, '');

  const count = ch => (src.match(new RegExp('\\' + ch, 'g')) || []).length;
  const pairs = { '(': ')', '{': '}', '[': ']' };
  const info = Object.entries(pairs).map(([a, b]) => `${a}${count(a)}/${b}${count(b)}`);
  const ok = Object.entries(pairs).every(([a, b]) => count(a) === count(b));
  if (!ok) bad++;
  console.log(`${ok ? 'OK  ' : 'FAIL'}  ${path.relative(root, f)}  ${info.join('  ')}`);
}
console.log(`\n共 ${files.length} 个 Swift 文件，${bad} 个不配平`);
process.exit(bad ? 1 : 0);