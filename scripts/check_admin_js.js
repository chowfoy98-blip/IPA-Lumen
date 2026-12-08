// 校验管理台单页内联 JS 语法（不执行，只编译）
const fs = require('fs');
const path = require('path');

const file = path.join(__dirname, '..', 'server', 'public', 'index.html');
const html = fs.readFileSync(file, 'utf8');
const scripts = [...html.matchAll(/<script(?![^>]*\bsrc=)[^>]*>([\s\S]*?)<\/script>/gi)].map(m => m[1]);

console.log('内联 script 块:', scripts.length, '，文件', Buffer.byteLength(html), '字节');
let bad = 0;
scripts.forEach((code, i) => {
  try {
    new Function(code);
    console.log(`  OK  第 ${i + 1} 块（${code.length} 字符）`);
  } catch (e) {
    bad++;
    console.log(`  FAIL 第 ${i + 1} 块: ${e.message}`);
  }
});
console.log(bad ? '存在语法错误' : '语法全部通过');
process.exit(bad ? 1 : 0);