/**
 * 约会令牌 · 后台服务
 * - App 端 API：激活码校验 / 申请行程 / 状态轮询
 * - 后台管理：登录、生成激活码、人工确认、编辑行程内容
 * 数据持久化到 data.json，零数据库依赖。
 */
const express = require('express');
const cookieParser = require('cookie-parser');
const path = require('path');
const crypto = require('crypto');
const store = require('./db');

const PORT = process.env.PORT || 8787;
const ADMIN_PASSWORD = process.env.ADMIN_PASSWORD || 'admin123';
const VIP_TIERS = ['Member', 'Silver', 'Gold', 'Platinum', 'Diamond', 'Titanium'];
const VIP_PERMANENT_TIER = 'Titanium';

function normalizeVipTier(value) {
  const tier = String(value || 'Member').trim();
  return VIP_TIERS.includes(tier) ? tier : null;
}

function vipSnapshot(record) {
  const tier = normalizeVipTier(record.vipTier) || 'Member';
  const expired = tier !== 'Member' && tier !== VIP_PERMANENT_TIER && record.vipExpiresAt && new Date(record.vipExpiresAt).getTime() <= Date.now();
  if (expired) {
    store.updateCode(record.code, { vipTier: 'Member', vipGrantedAt: null, vipExpiresAt: null });
    return { tier: 'Member', grantedAt: null, expiresAt: null, expired: true };
  }
  return { tier, grantedAt: record.vipGrantedAt || null, expiresAt: record.vipExpiresAt || null, expired: false };
}

const app = express();
app.use(express.json({ limit: '2mb' }));
app.use(cookieParser());

// ---------------- 数据层 ----------------

const DEFAULT_STEPS = [
  {
    id: 'restaurant',
    title: 'The Table',
    subtitle: 'DINNER',
    time: '6:30 PM',
    location: 'The Bund · Private Room',
    image: '',
    body: 'Your window table is reserved. A chef’s tasting menu, low light, and music kept quiet. No interruptions for two hours — the evening belongs only to the two of you.'
  },
  {
    id: 'walkway',
    title: 'The Walkway',
    subtitle: 'RIVERSIDE',
    time: '8:15 PM',
    location: 'Riverside Boardwalk',
    image: '',
    body: 'A slow walk after dinner while the lights come on one by one. A private viewing deck is held for you, with flowers and something warm to drink. Stay as long as you like.'
  },
  {
    id: 'together',
    title: 'Just the Two',
    subtitle: 'PRIVATE SCREENING',
    time: '9:00 PM',
    location: 'Private Screening Room',
    image: '',
    body: 'Time that belongs to no one else. The film, the playlist, the scent — all chosen to your taste. Once the door closes, the rest of the world stays outside.'
  },
  {
    id: 'private',
    title: 'The Suite',
    subtitle: 'PRIVATE SPACE',
    time: '10:30 PM',
    location: 'Penthouse Suite',
    image: '',
    body: 'The entire floor is yours, floor-to-ceiling windows over the river. Temperature, lighting and music are already set. Breakfast is delivered to your door in the morning.'
  }
];

/** 激活码：6 位纯数字，如 482915 */
function genCode() {
  let code;
  let guard = 0;
  do {
    code = String(crypto.randomInt(0, 1000000)).padStart(6, '0');
    guard++;
  } while (store.hasCode(code) && guard < 100);
  return code;
}

function defaultSchedule(suffix) {
  return {
    title: 'Your Private Itinerary',
    subtitle: 'CURATED FOR YOU',
    steps: DEFAULT_STEPS.map(s => ({ ...s, id: `${s.id}-${Date.now()}${suffix || ''}` }))
  };
}

/** 建码时的公共字段 */
function newRecord(code, note, suffix) {
  return {
    code,
    state: 'idle',
    disabled: false,
    createdAt: new Date().toISOString(),
    activateCount: 0,
    vipTier: 'Member',
    vipGrantedAt: null,
    vipExpiresAt: null,
    serviceType: null,
    preview: null,
    previewViewedVersion: 0,
    previewRefreshedAt: null,
    selectedPackage: null,
    packageSelectedAt: null,
    note,
    schedule: defaultSchedule(suffix)
  };
}

// ---------------- App API ----------------

/** 激活码校验 */
app.post('/api/activate', (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  if (!code) return res.status(400).json({ ok: false, message: 'Please enter your access code' });

  const record = store.getCode(code);
  // 激活码只能由后台生成后下发，未生成的码一律视为错误
  if (!record) {
    return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });
  }
  if (record.disabled) {
    return res.status(403).json({ ok: false, message: 'This code has been deactivated. Please contact your concierge.' });
  }

  const token = crypto
    .createHmac('sha256', 'yuehui-token')
    .update(code)
    .digest('hex')
    .slice(0, 32);

  // 记录首次激活时间与激活次数，后台可见
  const now = new Date().toISOString();
  const patch = { lastActivatedAt: now };
  if (!record.activatedAt) {
    patch.activatedAt = now;
    patch.activateCount = 1;
  } else {
    patch.activateCount = (record.activateCount || 1) + 1;
  }
  store.updateCode(code, patch);

  const vip = vipSnapshot(record);
  res.json({
    ok: true,
    token,
    code,
    vip,
    message: 'Access granted'
  });
});

/** 申请激活行程：把状态置为 pending，等待后台人工确认 */
app.post('/api/apply', (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });

  const vip = vipSnapshot(record);
  if (record.state === 'confirmed') {
    return res.json({ state: 'confirmed', vip, schedule: record.schedule });
  }
  if (record.state === 'rejected') {
    return res.json({ state: 'rejected', vip, message: record.message || 'Request declined' });
  }

  // 确认码已移到「等待礼宾确认」页，提交申请不再前置校验它
  store.updateCode(code, { state: 'pending', appliedAt: new Date().toISOString() });

  res.json({ state: 'pending', vip, message: 'Waiting for concierge confirmation' });
});

/** 轮询状态 */
app.get('/api/status', (req, res) => {
  const code = String(req.query.code || '').trim().toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ state: 'unknown', phase: 'unknown', message: 'That access code isn’t valid' });

  const vip = vipSnapshot(record);
  const phase = computePhase(record);

  const payload = {
    state: record.state,
    phase,
    vip,
    serviceType: record.serviceType || null,
    selectedPackage: record.selectedPackage || null,
    privateOrder: record.privateOrder || null,
    preview: previewSummary(record),
    message: phaseMessage(record, phase)
  };
  if (record.state === 'confirmed' && record.schedule) payload.schedule = record.schedule;
  res.json(payload);
});
// ---------------- 服务选择 / 预选行程 / 套餐 ----------------

const SERVICES = ['concierge', 'vip'];

/** 判断用户当前所处阶段 */
function computePhase(record) {
  if (record.state === 'rejected') return 'rejected';
  if (record.state === 'confirmed') return 'schedule';
  if (!record.serviceType) return 'service';
  if (!record.preview || !record.preview.confirmed) return 'preview_waiting';
  if ((record.previewViewedVersion || 0) < (record.preview.version || 0)) return 'preview_waiting';
  if (!record.selectedPackage) return 'preview';
  return 'package_pending';
}

function previewSummary(record) {
  const pv = record.preview;
  if (!pv) return null;
  return {
    version: pv.version || 1,
    confirmed: !!pv.confirmed,
    title: pv.title || '',
    subtitle: pv.subtitle || '',
    body: pv.body || '',
    image: pv.image || '',
    packages: Array.isArray(pv.packages) ? pv.packages : [],
    viewed: (record.previewViewedVersion || 0) >= (pv.version || 1)
  };
}

function phaseMessage(record, phase) {
  switch (phase) {
    case 'service': return 'Choose your service';
    case 'preview_waiting': return 'Your itinerary and services are being prepared';
    case 'preview': return 'Your preview is ready';
    case 'package_pending': return 'Waiting for itinerary confirmation';
    case 'schedule': return 'Confirmed by your concierge';
    case 'rejected': return record.message || 'Request declined. Please contact your concierge.';
    default: return '';
  }
}

/** 选择服务：贵宾服务仅限会员 */
app.post('/api/service', (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  const service = String(req.body?.service || '').trim().toLowerCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });
  if (record.disabled) return res.status(403).json({ ok: false, message: 'This code has been deactivated. Please contact your concierge.' });
  if (!SERVICES.includes(service)) return res.status(400).json({ ok: false, message: 'Unknown service' });

  if (service === 'vip') {
    const vip = vipSnapshot(record);
    if (vip.tier === 'Member') {
      return res.status(403).json({
        ok: false,
        code: 'VIP_ONLY',
        vip,
        message: 'VIP service is reserved for members. Please choose Concierge service.'
      });
    }
  }

  store.updateCode(code, { serviceType: service });
  const fresh = store.getCode(code);
  res.json({ ok: true, serviceType: service, phase: computePhase(fresh), vip: vipSnapshot(fresh), message: 'Service selected' });
});

/** 读取预选行程（不改变刷新时间） */
app.get('/api/preview', (req, res) => {
  const code = String(req.query.code || '').trim().toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });
  res.json({
    ok: true,
    phase: computePhase(record),
    preview: previewSummary(record),
    selectedPackage: record.selectedPackage || null,
    serviceType: record.serviceType || null
  });
});

/** 刷新：记录刷新时间，返回最新版本 */
app.post('/api/preview/refresh', (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });

  store.updateCode(code, { previewRefreshedAt: new Date().toISOString() });
  const fresh = store.getCode(code);
  res.json({
    ok: true,
    phase: computePhase(fresh),
    preview: previewSummary(fresh),
    selectedPackage: fresh.selectedPackage || null,
    refreshedAt: fresh.previewRefreshedAt || null
  });
});

/** 标记用户已查看某一版预选 */
app.post('/api/preview/view', (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  const version = Math.max(1, parseInt(req.body?.version, 10) || 1);
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });
  if (!record.preview) return res.status(409).json({ ok: false, message: 'No itinerary prepared yet' });

  // 只允许记录到已发布的版本，避免用户端伪造更高版本
  const seen = Math.min(version, record.preview.version || 1);
  store.updateCode(code, { previewViewedVersion: seen });
  const fresh = store.getCode(code);
  res.json({ ok: true, phase: computePhase(fresh), previewViewedVersion: seen });
});

/** 选择套餐 */
app.post('/api/package', (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  const packageId = String(req.body?.packageId || '').trim();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });
  if (!record.preview || !record.preview.confirmed) {
    return res.status(409).json({ ok: false, message: 'Itinerary is not confirmed yet' });
  }
  if ((record.previewViewedVersion || 0) < (record.preview.version || 1)) {
    return res.status(409).json({ ok: false, message: 'Please refresh to load the latest itinerary' });
  }
  const list = Array.isArray(record.preview.packages) ? record.preview.packages : [];
  const hit = list.find(p => String(p.id) === packageId);
  if (!hit) return res.status(400).json({ ok: false, message: 'Unknown package' });

  store.updateCode(code, { selectedPackage: packageId, packageSelectedAt: new Date().toISOString() });
  const fresh = store.getCode(code);
  res.json({ ok: true, phase: computePhase(fresh), selectedPackage: packageId, message: 'Waiting for itinerary confirmation' });
});


// ---------------- 会员申请认证 ----------------

const VIP_LEVELS = ['Silver', 'Gold', 'Platinum', 'Diamond', 'Titanium'];

/** App：提交会员认证申请 */
app.post('/api/vip/request', (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  const tier = String(req.body?.tier || '').trim();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });
  if (!VIP_LEVELS.includes(tier)) return res.status(400).json({ ok: false, message: 'Unknown membership level' });
  if (record.vipRequest && record.vipRequest.status === 'pending') {
    return res.status(409).json({ ok: false, message: 'Your request is already under review' });
  }
  const current = vipSnapshot(record);
  if (current.tier === tier) {
    return res.status(400).json({ ok: false, message: 'You already hold this level' });
  }

  const request = { tier, status: 'pending', requestedAt: new Date().toISOString() };
  store.updateCode(code, { vipRequest: request });
  res.json({ ok: true, vipRequest: request, message: 'Verification in progress' });
});
// ---------------- 私密商品橱窗 ----------------

const DEFAULT_PRODUCTS = [
  { id: 'p1', name: 'Champagne Flight', desc: 'Three curated vintages served in your suite.', price: '$1,880', image: '', active: true },
  { id: 'p2', name: 'Private Photographer', desc: 'Discreet 60-minute session with an edited album.', price: '$3,200', image: '', active: true },
  { id: 'p3', name: 'Late Checkout', desc: 'Keep the suite until 4 PM the next day.', price: '$980', image: '', active: true }
];

function loadProducts() {
  const raw = store.getSetting('products', null);
  if (!raw) {
    store.setSetting('products', JSON.stringify(DEFAULT_PRODUCTS));
    return DEFAULT_PRODUCTS.slice();
  }
  try {
    const list = JSON.parse(raw);
    return Array.isArray(list) ? list : [];
  } catch (e) {
    return [];
  }
}

function saveProducts(list) {
  store.setSetting('products', JSON.stringify(list));
}

/** App 端：橱窗商品（只返回上架的） */
app.get('/api/products', (req, res) => {
  const list = loadProducts().filter(p => p.active !== false);
  res.json({ ok: true, products: list });
});

/** App 端：提交私密选购，提交后直接放行到行程页 */
app.post('/api/order', (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  const ids = Array.isArray(req.body?.items) ? req.body.items.map(String) : [];
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: 'That access code isn’t valid' });

  const catalog = loadProducts();
  const picked = catalog.filter(p => ids.includes(String(p.id)));
  if (ids.length && !picked.length) return res.status(400).json({ ok: false, message: 'Unknown products' });

  const order = {
    items: picked.map(p => ({ id: p.id, name: p.name, price: p.price })),
    submittedAt: new Date().toISOString()
  };

  const patch = {
    privateOrder: order,
    state: 'confirmed',
    confirmedAt: record.confirmedAt || new Date().toISOString()
  };
  if (!record.schedule || !record.schedule.steps?.length) {
    patch.schedule = defaultSchedule('');
  }
  store.updateCode(code, patch);

  const fresh = store.getCode(code);
  res.json({
    ok: true,
    phase: computePhase(fresh),
    privateOrder: order,
    schedule: fresh.schedule,
    message: 'Order submitted'
  });
});

/** 后台：通过会员申请，直接授予该等级 */
app.post('/admin/api/vip/approve', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });
  if (!record.vipRequest || record.vipRequest.status !== 'pending') {
    return res.status(409).json({ ok: false, message: '没有待审批的申请' });
  }

  const tier = record.vipRequest.tier;
  const grantedAt = new Date();
  const expiresAt = tier === VIP_PERMANENT_TIER ? null : new Date(grantedAt.getTime() + 365 * 24 * 60 * 60 * 1000);

  store.updateCode(code, {
    vipTier: tier,
    vipGrantedAt: grantedAt.toISOString(),
    vipExpiresAt: expiresAt ? expiresAt.toISOString() : null,
    vipRequest: Object.assign({}, record.vipRequest, { status: 'approved', reviewedAt: grantedAt.toISOString() })
  });
  res.json({ ok: true, vip: vipSnapshot(store.getCode(code)), message: '已通过会员认证' });
});

/** 后台：驳回会员申请 */
app.post('/admin/api/vip/reject', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });
  if (!record.vipRequest) return res.status(409).json({ ok: false, message: '没有申请' });
  store.updateCode(code, {
    vipRequest: Object.assign({}, record.vipRequest, { status: 'rejected', reviewedAt: new Date().toISOString() })
  });
  res.json({ ok: true, message: '已驳回' });
});
// ---------------- 后台管理 ----------------

const sessions = new Set();

function auth(req, res, next) {
  const sid = req.cookies?.sid;
  if (!sid || !sessions.has(sid)) {
    return res.status(401).json({ ok: false, message: '未登录' });
  }
  next();
}

app.post('/admin/login', (req, res) => {
  const pwd = String(req.body?.password || '');
  const expect = store.getSetting('adminPassword', ADMIN_PASSWORD);
  if (pwd !== expect) return res.status(401).json({ ok: false, message: '密码错误' });

  const sid = crypto.randomBytes(16).toString('hex');
  sessions.add(sid);
  res.cookie('sid', sid, { httpOnly: true, sameSite: 'lax', maxAge: 86400000 });
  res.json({ ok: true });
});

/** 修改管理密码 */
app.post('/admin/api/password', auth, (req, res) => {
  const oldPwd = String(req.body?.oldPassword || '');
  const newPwd = String(req.body?.newPassword || '').trim();
  const expect = store.getSetting('adminPassword', ADMIN_PASSWORD);
  if (oldPwd !== expect) return res.status(403).json({ ok: false, message: '原密码错误' });
  if (newPwd.length < 6) return res.status(400).json({ ok: false, message: '新密码至少 6 位' });

  store.setSetting('adminPassword', newPwd);
  // 改密码后踢掉所有会话，强制重新登录
  sessions.clear();
  res.clearCookie('sid');
  res.json({ ok: true, message: '密码已修改，请重新登录' });
});

app.post('/admin/logout', (req, res) => {
  const sid = req.cookies?.sid;
  if (sid) sessions.delete(sid);
  res.clearCookie('sid');
  res.json({ ok: true });
});

/** 列表（支持搜索 / 状态筛选 / 分页，不传 page 则返回全量） */
app.get('/admin/api/list', auth, (req, res) => {
  const q = String(req.query.q || '').trim();
  const stateFilter = String(req.query.state || '').trim();
  const stats = store.stats();

  const page = parseInt(req.query.page, 10);
  const size = Math.max(1, Math.min(200, parseInt(req.query.size, 10) || 20));

  const result = store.queryCodes({
    q,
    state: stateFilter,
    page: Number.isFinite(page) && page > 0 ? page : 1,
    size: Number.isFinite(page) && page > 0 ? size : Math.max(1, store.count())
  });

  const list = result.list.map(c => ({
    code: c.code,
    state: c.state || 'idle',
    disabled: !!c.disabled,
    createdAt: c.createdAt,
    activatedAt: c.activatedAt || null,
    lastActivatedAt: c.lastActivatedAt || null,
    activateCount: c.activateCount || 0,
    appliedAt: c.appliedAt || null,
    confirmedAt: c.confirmedAt || null,
    vip: vipSnapshot(c),
    serviceType: c.serviceType || null,
    phase: computePhase(c),
    previewVersion: c.preview?.version || 0,
    previewConfirmed: !!c.preview?.confirmed,
    previewViewedVersion: c.previewViewedVersion || 0,
    selectedPackage: c.selectedPackage || null,
    hasSchedule: !!c.schedule,
    stepCount: c.schedule?.steps?.length || 0,
    note: c.note || ''
  }));

  if (Number.isFinite(page) && page > 0) {
    return res.json({
      ok: true,
      total: result.total,
      page: result.page,
      size: result.size,
      pages: result.pages,
      stats,
      list
    });
  }

  res.json({ ok: true, total: result.total, stats, list });
});

/** 批量生成激活码（后台生成后下发给用户） */
app.post('/admin/api/codes', auth, (req, res) => {
  const count = Math.max(1, Math.min(50, parseInt(req.body?.count, 10) || 1));
  const note = String(req.body?.note || '');
  const created = [];
  const items = [];

  for (let i = 0; i < count; i++) {
    let code;
    let guard = 0;
    do {
      code = genCode();
      guard++;
    } while (store.hasCode(code) && guard < 100);

    const record = newRecord(code, note, `-${i}`);
    store.insertCode(record);
    created.push(code);
    items.push({ code });
  }
  // codes 保持原来的字符串数组格式，items 带确认码供管理台一起发出去
  res.json({ ok: true, codes: created, items });
});

/** 新建激活码 */
app.post('/admin/api/code', auth, (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase() || genCode();
  if (store.hasCode(code)) return res.status(409).json({ ok: false, message: '激活码已存在' });

  const record = newRecord(code, String(req.body?.note || ''), '');
  store.insertCode(record);
  res.json({ ok: true, code });
});

/** 删除激活码 */
app.delete('/admin/api/code/:code', auth, (req, res) => {
  store.deleteCode(String(req.params.code || '').toUpperCase());
  res.json({ ok: true });
});

/** 停用 / 启用 */
app.post('/admin/api/toggle', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });

  const next = !record.disabled;
  store.updateCode(code, { disabled: next });
  res.json({ ok: true, disabled: next });
});

/** 手动授予或调整 VIP 等级；Titanium 永久，其余等级 365 天 */
app.post('/admin/api/vip', auth, (req, res) => {
  const code = String(req.body?.code || '').trim().toUpperCase();
  const tier = normalizeVipTier(req.body?.tier);
  if (!tier) return res.status(400).json({ ok: false, message: `VIP 等级必须是：${VIP_TIERS.join(' / ')}` });
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });
  if (tier === 'Member') {
    store.updateCode(code, { vipTier: tier, vipGrantedAt: null, vipExpiresAt: null });
  } else {
    const grantedAt = new Date();
    const expiresAt = tier === VIP_PERMANENT_TIER ? null : new Date(grantedAt.getTime() + 365 * 24 * 60 * 60 * 1000);
    store.updateCode(code, { vipTier: tier, vipGrantedAt: grantedAt.toISOString(), vipExpiresAt: expiresAt?.toISOString() || null });
  }
  res.json({ ok: true, vip: vipSnapshot(store.getCode(code)), message: tier === 'Member' ? '已恢复普通会员' : `已手动调整为 ${tier}` });
});

/** 人工确认（核心：必须后台手工点） */
app.post('/admin/api/confirm', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });

  const patch = {
    state: 'confirmed',
    confirmedAt: new Date().toISOString()
  };
  if (!record.schedule || !record.schedule.steps?.length) {
    patch.schedule = defaultSchedule('');
  }
  store.updateCode(code, patch);
  res.json({ ok: true });
});

/** 驳回 */
app.post('/admin/api/reject', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });

  store.updateCode(code, {
    state: 'rejected',
    message: String(req.body?.message || 'Request declined. Please contact your concierge.')
  });
  res.json({ ok: true });
});

/** 读取某条记录的服务 / 预选 / 套餐状态 */
app.get('/admin/api/preview/:code', auth, (req, res) => {
  const record = store.getCode(String(req.params.code || '').toUpperCase());
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });
  res.json({
    ok: true,
    serviceType: record.serviceType || null,
    phase: computePhase(record),
    preview: record.preview || null,
    previewViewedVersion: record.previewViewedVersion || 0,
    previewRefreshedAt: record.previewRefreshedAt || null,
    selectedPackage: record.selectedPackage || null
  });
});

/** 上传一版新的预选行程（版本号自增，确认状态重置为 false） */
app.post('/admin/api/preview', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });

  const prevVersion = record.preview?.version || 0;
  const packages = Array.isArray(req.body?.packages)
    ? req.body.packages.map((p, i) => ({
        id: String(p.id || ('pkg-' + (i + 1))),
        name: String(p.name || ''),
        price: String(p.price || ''),
        note: String(p.note || ''),
        items: Array.isArray(p.items)
          ? p.items.map(it => ({ label: String(it.label || ''), amount: String(it.amount || '') }))
          : []
      }))
    : [];

  const preview = {
    version: prevVersion + 1,
    confirmed: false,
    title: String(req.body?.title || 'Your Curated Evening'),
    subtitle: String(req.body?.subtitle || 'PREVIEW'),
    body: String(req.body?.body || ''),
    image: String(req.body?.image || ''),
    packages,
    updatedAt: new Date().toISOString()
  };

  // 新版本发布后，用户需要重新刷新才能查看
  store.updateCode(code, {
    preview,
    previewViewedVersion: 0,
    selectedPackage: null,
    packageSelectedAt: null
  });
  res.json({ ok: true, preview, message: '已上传第 ' + preview.version + ' 版' });
});

/** 确认当前版本的预选行程，用户看到后才能查看 */
app.post('/admin/api/preview/confirm', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });
  if (!record.preview) return res.status(409).json({ ok: false, message: '还没有上传预选行程' });

  const preview = Object.assign({}, record.preview, { confirmed: true });
  store.updateCode(code, { preview });
  res.json({ ok: true, preview, message: '已确认，用户可查看' });
});

/** 确认用户选择的套餐，放行到行程页 */
app.post('/admin/api/package/confirm', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });
  if (!record.selectedPackage) return res.status(409).json({ ok: false, message: '用户还没有选择套餐' });

  const patch = {
    state: 'confirmed',
    confirmedAt: new Date().toISOString()
  };
  if (!record.schedule || !record.schedule.steps?.length) {
    patch.schedule = defaultSchedule('');
  }
  store.updateCode(code, patch);
  res.json({ ok: true, message: '已确认套餐，用户可查看行程' });
});


/** 后台：单个客户的完整选择详情（服务 / 预选 / 套餐 / 私密选购 / 会员） */
app.get('/admin/api/detail/:code', auth, (req, res) => {
  const record = store.getCode(String(req.params.code || '').toUpperCase());
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });

  const packages = Array.isArray(record.preview?.packages) ? record.preview.packages : [];
  const picked = record.selectedPackage ? packages.find(p => String(p.id) === String(record.selectedPackage)) : null;

  res.json({
    ok: true,
    code: record.code,
    state: record.state,
    phase: computePhase(record),
    disabled: !!record.disabled,
    note: record.note || '',
    createdAt: record.createdAt,
    activatedAt: record.activatedAt || null,
    activateCount: record.activateCount || 0,
    serviceType: record.serviceType || null,
    vip: vipSnapshot(record),
    vipRequest: record.vipRequest || null,
    preview: record.preview ? {
      version: record.preview.version,
      confirmed: !!record.preview.confirmed,
      title: record.preview.title,
      subtitle: record.preview.subtitle,
      body: record.preview.body,
      packages: packages.map(p => ({ id: p.id, name: p.name, price: p.price, note: p.note || '' })),
      viewedVersion: record.previewViewedVersion || 0,
      refreshedAt: record.previewRefreshedAt || null
    } : null,
    selectedPackage: record.selectedPackage || null,
    selectedPackageName: picked ? picked.name : null,
    selectedPackagePrice: picked ? picked.price : null,
    privateOrder: record.privateOrder || null,
    schedule: record.schedule ? {
      title: record.schedule.title,
      startAt: record.schedule.startAt || null,
      stepCount: record.schedule.steps?.length || 0
    } : null
  });
});
/** 后台：橱窗商品列表（含下架） */
app.get('/admin/api/products', auth, (req, res) => {
  res.json({ ok: true, products: loadProducts() });
});

/** 后台：保存整份商品列表（增删改一次提交） */
app.post('/admin/api/products', auth, (req, res) => {
  const list = Array.isArray(req.body?.products) ? req.body.products : [];
  const cleaned = list.map((p, i) => ({
    id: String(p.id || ('p' + (i + 1))),
    name: String(p.name || '').trim(),
    desc: String(p.desc || ''),
    price: String(p.price || ''),
    image: String(p.image || ''),
    active: p.active !== false
  })).filter(p => p.name);
  saveProducts(cleaned);
  res.json({ ok: true, products: cleaned, message: '商品已保存' });
});
/** 读取某个码的行程详情 */
app.get('/admin/api/schedule/:code', auth, (req, res) => {
  const record = store.getCode(String(req.params.code || '').toUpperCase());
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });
  res.json({ ok: true, schedule: record.schedule });
});

/** 保存行程内容（手动填入） */
app.post('/admin/api/schedule', auth, (req, res) => {
  const code = String(req.body?.code || '').toUpperCase();
  const record = store.getCode(code);
  if (!record) return res.status(404).json({ ok: false, message: '不存在' });

  const { title, subtitle, steps } = req.body;
  const schedule = {
    title: String(title || 'Your Private Itinerary'),
    subtitle: String(subtitle || 'CURATED FOR YOU'),
    // 行程开始时间（ISO8601）。留空时 App 会按第一项的时间自动推算
    startAt: req.body.startAt ? String(req.body.startAt) : null,
    steps: Array.isArray(steps)
      ? steps.map((s, i) => ({
          id: String(s.id || `step-${i + 1}`),
          title: String(s.title || ''),
          subtitle: String(s.subtitle || ''),
          time: String(s.time || ''),
          location: String(s.location || ''),
          image: String(s.image || ''),
          body: String(s.body || '')
        }))
      : []
  };
  store.updateCode(code, { schedule });
  res.json({ ok: true });
});

// ---------------- 静态后台页面 ----------------

app.use('/admin', express.static(path.join(__dirname, 'public')));

app.get('/', (req, res) => res.redirect('/admin/'));


/** 一次性迁移：把库里已存的 ¥ 价格统一为 $ */
function migrateCurrency() {
  if (store.getSetting('currencyMigrated', '') === '1') return;
  const fix = (s) => (typeof s === 'string' ? s.replace(/¥/g, '$') : s);
  let touched = 0;

  // 商品橱窗
  const products = loadProducts().map(p => {
    if (typeof p.price === 'string' && p.price.indexOf('¥') >= 0) touched++;
    return Object.assign({}, p, { price: fix(p.price) });
  });
  saveProducts(products);

  // 每个客户：预选套餐 + 私密订单
  for (const c of store.allCodes()) {
    const patch = {};

    if (c.preview && Array.isArray(c.preview.packages)) {
      patch.preview = Object.assign({}, c.preview, {
        packages: c.preview.packages.map(pk => {
          if (typeof pk.price === 'string' && pk.price.indexOf('¥') >= 0) touched++;
          return Object.assign({}, pk, {
            price: fix(pk.price),
            items: Array.isArray(pk.items)
              ? pk.items.map(it => {
                  if (typeof it.amount === 'string' && it.amount.indexOf('¥') >= 0) touched++;
                  return Object.assign({}, it, { amount: fix(it.amount) });
                })
              : pk.items
          });
        })
      });
    }

    if (c.privateOrder && Array.isArray(c.privateOrder.items)) {
      patch.privateOrder = Object.assign({}, c.privateOrder, {
        items: c.privateOrder.items.map(it => {
          if (typeof it.price === 'string' && it.price.indexOf('¥') >= 0) touched++;
          return Object.assign({}, it, { price: fix(it.price) });
        })
      });
    }

    if (Object.keys(patch).length) store.updateCode(c.code, patch);
  }

  store.setSetting('currencyMigrated', '1');
  console.log(`[migrate] 货币符号已统一为 $（改动 ${touched} 处）`);
}

migrateCurrency();

const server = app.listen(PORT, () => {
  console.log(`约会令牌后台已启动: http://127.0.0.1:${PORT}/admin/`);
  console.log(`数据存储: ${store.kind === 'sqlite' ? 'SQLite (yuehui.db)' : 'JSON (data.json)'}`);
  console.log(`管理密码: ${store.getSetting('adminPassword', ADMIN_PASSWORD)}（可用环境变量 ADMIN_PASSWORD 覆盖）`);
});

// 优雅退出，确保 WAL 落盘
function shutdown() {
  server.close(() => {
    store.close();
    process.exit(0);
  });
  setTimeout(() => process.exit(0), 2000).unref();
}
process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
