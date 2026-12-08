// 接口联调测试：登录 → 建码 → 激活 → 申请 → 状态 → 确认 → 取行程 → VIP
// 用法：先启动服务，再 node test_api.js
const BASE = process.env.TEST_BASE || 'http://127.0.0.1:8787';
const PWD = process.env.ADMIN_PASSWORD || 'test123';
const TAG = '自动化测试';
let cookie = '';
let pass = 0, fail = 0;

function check(name, cond, extra) {
  if (cond) { console.log(`  PASS  ${name}`); pass++; }
  else { console.log(`  FAIL  ${name}${extra ? ' -> ' + JSON.stringify(extra) : ''}`); fail++; }
}

async function req(path, opts = {}) {
  opts.headers = Object.assign(
    { 'Content-Type': 'application/json' },
    cookie ? { Cookie: cookie } : {},
    opts.headers || {}
  );
  const res = await fetch(BASE + path, opts);
  const setCookie = res.headers.get('set-cookie');
  if (setCookie) cookie = setCookie.split(';')[0];
  let body = null;
  try { body = await res.json(); } catch (e) { body = null; }
  return { status: res.status, body };
}

async function cleanup() {
  await req('/admin/login', { method: 'POST', body: JSON.stringify({ password: PWD }) });
  const list = await req('/admin/api/list');
  for (const item of list.body?.list || []) {
    if (item.note === TAG || item.note === '批量测试' || item.note === '中文备注') {
      await req('/admin/api/code/' + item.code, { method: 'DELETE' });
    }
  }
  cookie = '';
}

(async () => {
  await cleanup();

  console.log('== 1. 未登录访问受保护接口 ==');
  let r = await req('/admin/api/list');
  check('未登录返回 401', r.status === 401, r);

  console.log('== 2. 错误密码登录 ==');
  r = await req('/admin/login', { method: 'POST', body: JSON.stringify({ password: 'wrong' }) });
  check('错误密码返回 401', r.status === 401, r);

  console.log('== 3. 正确密码登录 ==');
  r = await req('/admin/login', { method: 'POST', body: JSON.stringify({ password: PWD }) });
  check('登录成功', r.status === 200 && r.body?.ok === true, r);
  check('拿到 session cookie', cookie.startsWith('sid='), cookie);

  console.log('== 4. 生成激活码（6 位纯数字）==');
  r = await req('/admin/api/code', { method: 'POST', body: JSON.stringify({ code: '900001', note: TAG }) });
  check('建码成功', r.status === 200 && r.body?.ok, r);
  check('不再返回确认码', r.body?.confirmCode === undefined, r.body);
  const CODE = '900001';

  r = await req('/admin/api/code', { method: 'POST', body: JSON.stringify({ code: CODE }) });
  check('重复建码返回 409', r.status === 409, r);

  r = await req('/admin/api/codes', { method: 'POST', body: JSON.stringify({ count: 5, note: TAG }) });
  const batch = r.body?.codes || [];
  check('批量生成 5 个', batch.length === 5, batch);
  check('批量码为 6 位纯数字', batch.every(c => /^\d{6}$/.test(c)), batch);
  check('批量码互不重复', new Set(batch).size === batch.length, batch);
  check('批量不再返回确认码', (r.body?.items || []).every(x => x.confirmCode === undefined), r.body?.items);
  for (const c of batch) await req('/admin/api/code/' + c, { method: 'DELETE' });

  r = await req('/admin/api/codes', { method: 'POST', body: JSON.stringify({ count: 999, note: TAG }) });
  check('批量数量上限夹到 50', r.body?.codes?.length === 50, r.body?.codes?.length);
  for (const c of r.body?.codes || []) await req('/admin/api/code/' + c, { method: 'DELETE' });

  console.log('== 5. App 端激活 ==');
  r = await req('/api/activate', { method: 'POST', body: JSON.stringify({ code: '000000' }) });
  check('不存在的码返回 404', r.status === 404, r);
  check('文案 That access code isn’t valid', r.body?.message === 'That access code isn’t valid', r.body);

  r = await req('/api/activate', { method: 'POST', body: JSON.stringify({ code: '  900001  ' }) });
  check('空格也能激活（服务端 trim）', r.status === 200 && r.body?.ok === true, r);
  check('返回 token', typeof r.body?.token === 'string' && r.body.token.length === 32, r.body);
  check('文案 Access granted', r.body?.message === 'Access granted', r.body);
  check('不再返回 verified 字段', r.body?.verified === undefined, r.body);

  await req('/api/activate', { method: 'POST', body: JSON.stringify({ code: CODE }) });
  r = await req('/admin/api/list');
  const actItem = r.body?.list?.find(x => x.code === CODE);
  check('后台记录激活次数 = 2', actItem?.activateCount === 2, actItem);
  check('新用户默认 Member', actItem?.vip?.tier === 'Member', actItem?.vip);
  check('列表不再返回确认码', actItem?.confirmCode === undefined, actItem);

  console.log('== 6. VIP 手动管理 ==');
  for (const tier of ['Silver', 'Gold', 'Platinum', 'Diamond']) {
    r = await req('/admin/api/vip', { method: 'POST', body: JSON.stringify({ code: CODE, tier }) });
    check(`${tier} 授予成功`, r.status === 200 && r.body?.vip?.tier === tier, r.body);
    check(`${tier} 有效期 365 天`, !!r.body?.vip?.expiresAt && Date.parse(r.body.vip.expiresAt) - Date.parse(r.body.vip.grantedAt) === 365 * 24 * 60 * 60 * 1000, r.body?.vip);
  }
  r = await req('/admin/api/vip', { method: 'POST', body: JSON.stringify({ code: CODE, tier: 'Titanium' }) });
  check('Titanium 永久无到期日', r.body?.vip?.expiresAt === null, r.body?.vip);
  r = await req('/admin/api/vip', { method: 'POST', body: JSON.stringify({ code: CODE, tier: 'Member' }) });
  check('可降回 Member', r.body?.vip?.tier === 'Member', r.body);
  r = await req('/admin/api/vip', { method: 'POST', body: JSON.stringify({ code: CODE, tier: 'Nope' }) });
  check('拒绝无效等级', r.status === 400, r);

  console.log('== 7. 选择服务 ==');
  r = await req('/api/service', { method: 'POST', body: JSON.stringify({ code: CODE, service: 'concierge' }) });
  check('礼宾服务可选', r.body?.ok === true && r.body?.phase === 'preview_waiting', r.body);
  r = await req('/api/service', { method: 'POST', body: JSON.stringify({ code: CODE, service: 'vip' }) });
  check('非会员选贵宾 403', r.status === 403, r);
  check('返回 VIP_ONLY', r.body?.code === 'VIP_ONLY', r.body);
  r = await req('/api/service', { method: 'POST', body: JSON.stringify({ code: CODE, service: 'bogus' }) });
  check('未知服务 400', r.status === 400, r);

  console.log('== 8. 上传预选行程 ==');
  r = await req('/admin/api/preview', {
    method: 'POST',
    body: JSON.stringify({
      code: CODE,
      title: 'Your Curated Evening',
      subtitle: 'PREVIEW',
      body: 'A preview of your evening.',
      packages: [
        { id: 'essential', name: 'Essential', price: '$3,880', items: [{ label: 'Dinner', amount: '$1,200' }] },
        { id: 'signature', name: 'Signature', price: '$6,880', items: [{ label: 'Dinner', amount: '$1,200' }, { label: 'Car', amount: '$800' }] }
      ]
    })
  });
  check('上传 v1 成功', r.body?.preview?.version === 1, r.body?.preview);
  check('默认未确认', r.body?.preview?.confirmed === false, r.body?.preview);

  console.log('== 9. 未确认不能选套餐 ==');
  r = await req('/api/package', { method: 'POST', body: JSON.stringify({ code: CODE, packageId: 'essential' }) });
  check('未确认返回 409', r.status === 409, r);

  console.log('== 10. 确认预选 ==');
  r = await req('/admin/api/preview/confirm', { method: 'POST', body: JSON.stringify({ code: CODE }) });
  check('确认成功', r.body?.ok === true && r.body?.preview?.confirmed === true, r.body);
  r = await req('/api/status?code=' + CODE);
  check('phase=preview_waiting（尚未查看）', r.body?.phase === 'preview_waiting', r.body?.phase);

  console.log('== 11. 用户查看 ==');
  r = await req('/api/preview/view', { method: 'POST', body: JSON.stringify({ code: CODE, version: 1 }) });
  check('标记已查看', r.body?.ok === true, r.body);
  r = await req('/api/status?code=' + CODE);
  check('phase=preview', r.body?.phase === 'preview', r.body?.phase);

  console.log('== 12. 选择套餐 ==');
  r = await req('/api/package', { method: 'POST', body: JSON.stringify({ code: CODE, packageId: 'signature' }) });
  check('选套餐成功 package_pending', r.body?.ok === true && r.body?.phase === 'package_pending', r.body);
  r = await req('/api/package', { method: 'POST', body: JSON.stringify({ code: CODE, packageId: 'nope' }) });
  check('未知套餐 400', r.status === 400, r);

  console.log('== 13. 上传第二版需刷新 ==');
  r = await req('/admin/api/preview', {
    method: 'POST',
    body: JSON.stringify({
      code: CODE,
      title: 'Second Edition',
      packages: [{ id: 'essential', name: 'Essential', price: '$3,880' }]
    })
  });
  check('上传 v2', r.body?.preview?.version === 2, r.body?.preview);
  check('新版本重置为未确认', r.body?.preview?.confirmed === false, r.body?.preview);
  r = await req('/api/status?code=' + CODE);
  check('回到 preview_waiting', r.body?.phase === 'preview_waiting', r.body?.phase);

  r = await req('/api/preview/refresh', { method: 'POST', body: JSON.stringify({ code: CODE }) });
  check('刷新拿到 v2', r.body?.preview?.version === 2, r.body?.preview);
  check('刷新后仍待确认', r.body?.preview?.confirmed === false, r.body?.preview);

  console.log('== 14. 确认第二版并选套餐 ==');
  await req('/admin/api/preview/confirm', { method: 'POST', body: JSON.stringify({ code: CODE }) });
  await req('/api/preview/view', { method: 'POST', body: JSON.stringify({ code: CODE, version: 2 }) });
  r = await req('/api/package', { method: 'POST', body: JSON.stringify({ code: CODE, packageId: 'essential' }) });
  check('第二轮选套餐成功', r.body?.phase === 'package_pending', r.body);

  console.log('== 15. 管理员确认套餐 → 行程 ==');
  r = await req('/admin/api/package/confirm', { method: 'POST', body: JSON.stringify({ code: CODE }) });
  check('确认成功', r.body?.ok === true, r);
  r = await req('/api/status?code=' + CODE);
  check('phase=schedule', r.body?.phase === 'schedule', r.body?.phase);
  check('带回行程', !!r.body?.schedule, r.body);
  console.log('== 16. 停用 / 启用 ==');
  r = await req('/admin/api/toggle', { method: 'POST', body: JSON.stringify({ code: CODE }) });
  check('停用成功', r.body?.disabled === true, r);
  r = await req('/api/activate', { method: 'POST', body: JSON.stringify({ code: CODE }) });
  check('停用后激活 403', r.status === 403, r);
  await req('/admin/api/toggle', { method: 'POST', body: JSON.stringify({ code: CODE }) });

  console.log('== 17. 驳回流程 ==');
  await req('/admin/api/code', { method: 'POST', body: JSON.stringify({ code: '900002', note: TAG }) });
  await req('/api/apply', { method: 'POST', body: JSON.stringify({ code: '900002' }) });
  r = await req('/admin/api/reject', { method: 'POST', body: JSON.stringify({ code: '900002', message: 'Fully booked' }) });
  check('驳回成功', r.body?.ok, r);
  r = await req('/api/status?code=900002');
  check('App 看到 rejected', r.body?.state === 'rejected', r);
  check('驳回文案透传', r.body?.message === 'Fully booked', r);

  console.log('== 18. 删除 ==');
  r = await req('/admin/api/code/900002', { method: 'DELETE' });
  check('删除成功', r.body?.ok, r);
  r = await req('/api/activate', { method: 'POST', body: JSON.stringify({ code: '900002' }) });
  check('删除后激活 404', r.status === 404, r);

  console.log('== 19. 搜索 / 筛选 / 分页 ==');
  r = await req('/admin/api/list');
  check('列表带 total 与 stats', typeof r.body?.total === 'number' && !!r.body?.stats, r.body);
  r = await req('/admin/api/list?q=900001');
  check('关键词搜索命中', r.body?.list?.length === 1 && r.body.list[0].code === CODE, r.body);
  r = await req('/admin/api/list?q=ZZZZZZ');
  check('搜索无结果返回空', r.body?.list?.length === 0, r.body);
  r = await req('/admin/api/list?state=confirmed');
  check('按状态筛选全为 confirmed', (r.body?.list || []).every(x => x.state === 'confirmed'), r.body);
  r = await req('/admin/api/list?page=1&size=1');
  check('分页 size=1 只返回 1 条', r.body?.list?.length === 1, r.body);

  console.log('== 20. 中文备注搜索 ==');
  r = await req('/admin/api/codes', { method: 'POST', body: JSON.stringify({ count: 2, note: '中文备注' }) });
  const zh = r.body?.codes || [];
  r = await req('/admin/api/list?q=' + encodeURIComponent('中文'));
  check('中文备注搜索命中 2 条', r.body?.total === 2, r.body);
  for (const c of zh) await req('/admin/api/code/' + c, { method: 'DELETE' });

  console.log('== 21. 修改管理密码 ==');
  r = await req('/admin/api/password', { method: 'POST', body: JSON.stringify({ oldPassword: 'wrong', newPassword: 'newpass123' }) });
  check('原密码错误 403', r.status === 403, r);
  r = await req('/admin/api/password', { method: 'POST', body: JSON.stringify({ oldPassword: PWD, newPassword: '123' }) });
  check('新密码过短 400', r.status === 400, r);
  r = await req('/admin/api/password', { method: 'POST', body: JSON.stringify({ oldPassword: PWD, newPassword: 'newpass123' }) });
  check('改密码成功', r.status === 200 && r.body?.ok, r);
  r = await req('/admin/api/list');
  check('改密码后旧会话失效 401', r.status === 401, r);
  cookie = '';
  r = await req('/admin/login', { method: 'POST', body: JSON.stringify({ password: 'newpass123' }) });
  check('新密码可登录', r.status === 200 && r.body?.ok, r);
  r = await req('/admin/api/password', { method: 'POST', body: JSON.stringify({ oldPassword: 'newpass123', newPassword: PWD }) });
  check('密码改回原值', r.status === 200 && r.body?.ok, r);
  cookie = '';
  await req('/admin/login', { method: 'POST', body: JSON.stringify({ password: PWD }) });

  console.log('== 22. 登出 ==');
  r = await req('/admin/logout', { method: 'POST' });
  check('登出成功', r.body?.ok, r);
  cookie = '';
  r = await req('/admin/api/list');
  check('登出后 401', r.status === 401, r);

  console.log('== 23. 收尾清理 ==');
  const again = await req('/admin/login', { method: 'POST', body: JSON.stringify({ password: PWD }) });
  if (again.status === 200) {
    const all = await req('/admin/api/list');
    for (const x of (all.body?.list || [])) {
      if (x.note === TAG || x.note === '批量测试' || x.note === '中文备注') {
        await req('/admin/api/code/' + encodeURIComponent(x.code), { method: 'DELETE' });
      }
    }
    const after = await req('/admin/api/list');
    check('测试码已清理干净', (after.body?.list || []).filter(x => x.note === TAG).length === 0);
  }

  console.log(`\n结果: ${pass} 通过, ${fail} 失败`);
  process.exit(fail === 0 ? 0 : 1);
})().catch(e => { console.error('测试异常:', e); process.exit(1); });
