// 端到端链路：激活 → 选服务 → 预选上传/确认 → 查看 → 选套餐 → 确认 → 行程
const BASE = process.env.TEST_BASE || 'http://127.0.0.1:8787';
const PWD = process.env.ADMIN_PASSWORD || 'test123';

const j = (r) => r.json().catch(() => ({}));
const post = (p, b, h) =>
  fetch(BASE + p, {
    method: 'POST',
    headers: Object.assign({ 'Content-Type': 'application/json' }, h || {}),
    body: JSON.stringify(b || {}),
  });
const get = (p, h) => fetch(BASE + p, { headers: h || {} });

let pass = 0, fail = 0;
function ok(name, cond, extra) {
  if (cond) { pass++; console.log('  PASS  ' + name); }
  else { fail++; console.log('  FAIL  ' + name + (extra ? '  → ' + JSON.stringify(extra) : '')); }
}

(async () => {
  console.log('== 0. 管理员登录并建码 ==');
  const login = await post('/admin/login', { password: PWD });
  const ck = login.headers.get('set-cookie').split(';')[0];
  const H = { Cookie: ck };

  const CODE = '8' + String(Date.now()).slice(-5);
  await j(await fetch(BASE + '/admin/api/code/' + CODE, { method: 'DELETE', headers: H }));
  const made = await j(await post('/admin/api/code', { code: CODE, note: '端到端链路验证' }, H));
  ok('建码成功（6 位数字）', made.ok === true && /^\d{6}$/.test(CODE), made);

  console.log('== 1. 激活 ==');
  const act = await j(await post('/api/activate', { code: CODE }));
  ok('激活成功', act.ok === true && act.message === 'Access granted', act);

  console.log('== 2. 激活后进入服务选择 ==');
  let st = await j(await get('/api/status?code=' + CODE));
  ok('phase=service', st.phase === 'service', st.phase);
  ok('phase 文案 Choose your service', st.message === 'Choose your service', st.message);

  const svc = await j(await post('/api/service', { code: CODE, service: 'concierge' }));
  ok('选择礼宾服务成功', svc.ok === true && svc.phase === 'preview_waiting', svc);

  console.log('== 3. 上传并确认预选行程 ==');
  const pv = await j(await post('/admin/api/preview', {
    code: CODE,
    title: 'Your Curated Evening',
    subtitle: 'PREVIEW',
    body: 'A night designed around the two of you.',
    packages: [
      { id: 'essential', name: 'Essential', price: '$3,880', items: [{ label: 'Dinner for two', amount: '$1,200' }, { label: 'Riverside walk', amount: 'Included' }] },
      { id: 'signature', name: 'Signature', price: '$6,880', items: [{ label: 'Dinner for two', amount: '$1,200' }, { label: 'Private car', amount: '$800' }] }
    ]
  }, H));
  ok('上传 v1', pv.preview?.version === 1, pv.preview);

  st = await j(await get('/api/status?code=' + CODE));
  ok('未确认时仍 preview_waiting', st.phase === 'preview_waiting', st.phase);
  ok('preview.confirmed=false', st.preview?.confirmed === false, st.preview);

  const cf = await j(await post('/admin/api/preview/confirm', { code: CODE }, H));
  ok('确认预选成功', cf.ok === true && cf.preview?.confirmed === true, cf);

  console.log('== 4. 用户查看预选 ==');
  const vw = await j(await post('/api/preview/view', { code: CODE, version: 1 }));
  ok('标记已查看', vw.ok === true && vw.phase === 'preview', vw);

  console.log('== 5. 选择套餐 ==');
  const pick = await j(await post('/api/package', { code: CODE, packageId: 'signature' }));
  ok('选套餐成功 package_pending', pick.ok === true && pick.phase === 'package_pending', pick);

  st = await j(await get('/api/status?code=' + CODE));
  ok('status 带回已选套餐', st.selectedPackage === 'signature', st.selectedPackage);

  console.log('== 6. 管理员确认套餐 ==');
  const pc = await j(await post('/admin/api/package/confirm', { code: CODE }, H));
  ok('确认套餐成功', pc.ok === true, pc);

  console.log('== 7. App 拿到行程 ==');
  st = await j(await get('/api/status?code=' + CODE));
  ok('phase=schedule', st.phase === 'schedule', st.phase);
  ok('带回 4 项行程', st.schedule?.steps?.length === 4, st.schedule?.steps?.length);
  console.log('    行程项:', (st.schedule?.steps || []).map(s => s.title).join(' / '));

  console.log('== 8. 清理 ==');
  const del = await fetch(BASE + '/admin/api/code/' + CODE, { method: 'DELETE', headers: H });
  ok('删除测试码', del.status === 200, del.status);

  console.log('\n结果: ' + pass + ' 通过, ' + fail + ' 失败');
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.error('执行出错:', e); process.exit(1); });
