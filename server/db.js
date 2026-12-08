/**
 * 数据层：SQLite（Node 内置 node:sqlite，零额外依赖）
 * - 若运行环境没有 node:sqlite，自动降级为 data.json，接口完全一致
 * - 首次启动自动把旧的 data.json 迁移进 SQLite
 */
const fs = require('fs');
const path = require('path');

const DB_FILE = path.join(__dirname, 'yuehui.db');
const JSON_FILE = path.join(__dirname, 'data.json');

let sqlite = null;
try {
  sqlite = require('node:sqlite');
} catch (e) {
  console.warn('[db] node:sqlite 不可用，降级为 JSON 存储:', e.message);
}

// ---------------- SQLite 实现 ----------------

function createSqliteStore() {
  const db = new sqlite.DatabaseSync(DB_FILE);
  db.exec(`
    PRAGMA journal_mode = WAL;
    PRAGMA synchronous = NORMAL;

    CREATE TABLE IF NOT EXISTS settings (
      key   TEXT PRIMARY KEY,
      value TEXT NOT NULL
    );

    CREATE TABLE IF NOT EXISTS codes (
      code              TEXT PRIMARY KEY,
      state             TEXT NOT NULL DEFAULT 'idle',
      disabled          INTEGER NOT NULL DEFAULT 0,
      created_at        TEXT NOT NULL,
      activated_at      TEXT,
      last_activated_at TEXT,
      activate_count    INTEGER NOT NULL DEFAULT 0,
      applied_at        TEXT,
      confirmed_at      TEXT,
      confirm_code      TEXT,
      verified_at       TEXT,
      note              TEXT NOT NULL DEFAULT '',
      message           TEXT,
      schedule          TEXT,
      vip_tier          TEXT NOT NULL DEFAULT 'Member',
      vip_granted_at    TEXT,
      vip_expires_at    TEXT,
      service_type            TEXT,
      preview                 TEXT,
      preview_viewed_version  INTEGER NOT NULL DEFAULT 0,
      preview_refreshed_at    TEXT,
      selected_package        TEXT,
      package_selected_at     TEXT,
      private_order           TEXT,
      vip_request             TEXT
    );

    CREATE INDEX IF NOT EXISTS idx_codes_state     ON codes(state);
    CREATE INDEX IF NOT EXISTS idx_codes_created   ON codes(created_at DESC);
    CREATE INDEX IF NOT EXISTS idx_codes_applied   ON codes(applied_at DESC);
  `);

  // 老库升级：缺列就补，保证已部署的 yuehui.db 能直接用
  function ensureColumn(table, column, decl) {
    const cols = db.prepare(`PRAGMA table_info(${table})`).all().map(c => c.name);
    if (!cols.includes(column)) {
      db.exec(`ALTER TABLE ${table} ADD COLUMN ${column} ${decl}`);
      console.log(`[db] 升级：${table} 增加列 ${column}`);
    }
  }
  ensureColumn('codes', 'confirm_code', 'TEXT');
  ensureColumn('codes', 'verified_at', 'TEXT');
  ensureColumn('codes', 'vip_tier', "TEXT NOT NULL DEFAULT 'Member'");
  ensureColumn('codes', 'vip_granted_at', 'TEXT');
  ensureColumn('codes', 'vip_expires_at', 'TEXT');
  ensureColumn('codes', 'service_type', 'TEXT');
  ensureColumn('codes', 'preview', 'TEXT');
  ensureColumn('codes', 'preview_viewed_version', 'INTEGER NOT NULL DEFAULT 0');
  ensureColumn('codes', 'preview_refreshed_at', 'TEXT');
  ensureColumn('codes', 'selected_package', 'TEXT');
  ensureColumn('codes', 'package_selected_at', 'TEXT');
  ensureColumn('codes', 'private_order', 'TEXT');
  ensureColumn('codes', 'vip_request', 'TEXT');

  const stmtCache = new Map();
  function stmt(sql) {
    let s = stmtCache.get(sql);
    if (!s) { s = db.prepare(sql); stmtCache.set(sql, s); }
    return s;
  }

  function rowToRecord(row) {
    if (!row) return null;
    return {
      code: row.code,
      state: row.state || 'idle',
      disabled: !!row.disabled,
      createdAt: row.created_at,
      activatedAt: row.activated_at || null,
      lastActivatedAt: row.last_activated_at || null,
      activateCount: row.activate_count || 0,
      appliedAt: row.applied_at || null,
      confirmedAt: row.confirmed_at || null,
      confirmCode: row.confirm_code || null,
      verifiedAt: row.verified_at || null,
       vipTier: row.vip_tier || 'Member',
       vipGrantedAt: row.vip_granted_at || null,
       vipExpiresAt: row.vip_expires_at || null,
       serviceType: row.service_type || null,
       preview: row.preview ? safeParse(row.preview) : null,
       previewViewedVersion: row.preview_viewed_version || 0,
       previewRefreshedAt: row.preview_refreshed_at || null,
       selectedPackage: row.selected_package || null,
       packageSelectedAt: row.package_selected_at || null,
       privateOrder: row.private_order ? safeParse(row.private_order) : null,
       vipRequest: row.vip_request ? safeParse(row.vip_request) : null,
      note: row.note || '',
      message: row.message || null,
      schedule: row.schedule ? safeParse(row.schedule) : null
    };
  }

  return {
    kind: 'sqlite',

    getSetting(key, fallback) {
      const row = stmt('SELECT value FROM settings WHERE key = ?').get(key);
      return row ? row.value : fallback;
    },

    setSetting(key, value) {
      stmt('INSERT INTO settings (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value')
        .run(key, String(value));
    },

    getCode(code) {
      return rowToRecord(stmt('SELECT * FROM codes WHERE code = ?').get(code));
    },

    hasCode(code) {
      return !!stmt('SELECT 1 FROM codes WHERE code = ?').get(code);
    },

    insertCode(record) {
      stmt(`INSERT INTO codes
        (code, state, disabled, created_at, activated_at, last_activated_at,
         activate_count, applied_at, confirmed_at, confirm_code, verified_at,
         note, message, schedule, vip_tier, vip_granted_at, vip_expires_at,
         service_type, preview, preview_viewed_version, preview_refreshed_at,
         selected_package, package_selected_at, private_order, vip_request)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`)
        .run(
          record.code,
          record.state || 'idle',
          record.disabled ? 1 : 0,
          record.createdAt || new Date().toISOString(),
          record.activatedAt || null,
          record.lastActivatedAt || null,
          record.activateCount || 0,
          record.appliedAt || null,
          record.confirmedAt || null,
          record.confirmCode || null,
          record.verifiedAt || null,
          record.note || '',
          record.message || null,
          record.schedule ? JSON.stringify(record.schedule) : null,
           record.vipTier || 'Member',
           record.vipGrantedAt || null,
           record.vipExpiresAt || null,
           record.serviceType || null,
           record.preview ? JSON.stringify(record.preview) : null,
           record.previewViewedVersion || 0,
           record.previewRefreshedAt || null,
           record.selectedPackage || null,
           record.packageSelectedAt || null,
           record.privateOrder ? JSON.stringify(record.privateOrder) : null
        );
    },

    /** 只更新传入的字段 */
    updateCode(code, patch) {
      const map = {
        state: 'state',
        disabled: 'disabled',
        activatedAt: 'activated_at',
        lastActivatedAt: 'last_activated_at',
        activateCount: 'activate_count',
        appliedAt: 'applied_at',
        confirmedAt: 'confirmed_at',
        confirmCode: 'confirm_code',
        verifiedAt: 'verified_at',
        note: 'note',
        message: 'message',
        schedule: 'schedule',
         vipTier: 'vip_tier',
         vipGrantedAt: 'vip_granted_at',
         vipExpiresAt: 'vip_expires_at',
         serviceType: 'service_type',
         preview: 'preview',
         previewViewedVersion: 'preview_viewed_version',
         previewRefreshedAt: 'preview_refreshed_at',
         selectedPackage: 'selected_package',
         packageSelectedAt: 'package_selected_at',
         privateOrder: 'private_order',
         vipRequest: 'vip_request'
      };
      const sets = [];
      const vals = [];
      for (const [k, col] of Object.entries(map)) {
        if (!(k in patch)) continue;
        sets.push(`${col} = ?`);
        let v = patch[k];
        if (k === 'disabled') v = v ? 1 : 0;
        if (k === 'schedule') v = v ? JSON.stringify(v) : null;
        if (k === 'preview') v = v ? JSON.stringify(v) : null;
        if (k === 'privateOrder') v = v ? JSON.stringify(v) : null;
        if (k === 'vipRequest') v = v ? JSON.stringify(v) : null;
        vals.push(v === undefined ? null : v);
      }
      if (!sets.length) return;
      vals.push(code);
      stmt(`UPDATE codes SET ${sets.join(', ')} WHERE code = ?`).run(...vals);
    },

    deleteCode(code) {
      stmt('DELETE FROM codes WHERE code = ?').run(code);
    },

    /** 返回全部记录 */
    allCodes() {
      return stmt('SELECT * FROM codes').all().map(rowToRecord);
    },

    /**
     * 搜索 + 筛选 + 分页，全部下推到 SQL
     * @param {{q?:string, state?:string, page?:number, size?:number}} opt
     */
    queryCodes(opt = {}) {
      const where = [];
      const params = [];

      const q = String(opt.q || '').trim();
      if (q) {
        where.push('(UPPER(code) LIKE ? OR UPPER(note) LIKE ?)');
        const like = `%${q.toUpperCase()}%`;
        params.push(like, like);
      }

      const state = String(opt.state || '').trim();
      if (state && state !== 'all') {
        if (state === 'disabled') {
          where.push('disabled = 1');
        } else if (state === 'activated') {
          where.push('activate_count > 0');
        } else {
          where.push('state = ? AND disabled = 0');
          params.push(state);
        }
      }

      const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
      const total = stmt(`SELECT COUNT(*) AS n FROM codes ${whereSql}`).get(...params).n;

      const size = Math.max(1, Math.min(200, opt.size || 20));
      const page = Math.max(1, opt.page || 1);
      const offset = (page - 1) * size;

      const rows = stmt(
        `SELECT * FROM codes ${whereSql}
         ORDER BY COALESCE(applied_at, created_at) DESC
         LIMIT ? OFFSET ?`
      ).all(...params, size, offset);

      return {
        total,
        page,
        size,
        pages: Math.max(1, Math.ceil(total / size)),
        list: rows.map(rowToRecord)
      };
    },

    /** 统计各状态数量 */
    stats() {
      const row = stmt(`
        SELECT
          COUNT(*)                                                AS total,
          SUM(CASE WHEN disabled = 0 AND state = 'idle'      THEN 1 ELSE 0 END) AS idle,
          SUM(CASE WHEN disabled = 0 AND state = 'pending'   THEN 1 ELSE 0 END) AS pending,
          SUM(CASE WHEN disabled = 0 AND state = 'confirmed' THEN 1 ELSE 0 END) AS confirmed,
          SUM(CASE WHEN disabled = 0 AND state = 'rejected'  THEN 1 ELSE 0 END) AS rejected,
          SUM(CASE WHEN disabled = 1                         THEN 1 ELSE 0 END) AS disabled,
          SUM(CASE WHEN activate_count > 0                   THEN 1 ELSE 0 END) AS activated
        FROM codes
      `).get();
      return {
        total: row.total || 0,
        idle: row.idle || 0,
        pending: row.pending || 0,
        confirmed: row.confirmed || 0,
        rejected: row.rejected || 0,
        disabled: row.disabled || 0,
        activated: row.activated || 0
      };
    },

    count() {
      return stmt('SELECT COUNT(*) AS n FROM codes').get().n;
    },

    /** 确认码是否已被占用（尽量让每个用户拿到的确认码不同） */
    hasConfirmCode(value) {
      return !!stmt('SELECT 1 FROM codes WHERE confirm_code = ?').get(String(value));
    },

    close() { try { db.close(); } catch (e) { /* ignore */ } }
  };
}

// ---------------- JSON 降级实现 ----------------

function createJsonStore() {
  function read() {
    if (!fs.existsSync(JSON_FILE)) {
      return { settings: {}, codes: {} };
    }
    try {
      const db = JSON.parse(fs.readFileSync(JSON_FILE, 'utf8'));
      db.settings = db.settings || {};
      db.codes = db.codes || {};
      return db;
    } catch (e) {
      console.error('[db] data.json 损坏，已重建', e.message);
      return { settings: {}, codes: {} };
    }
  }
  function write(db) {
    fs.writeFileSync(JSON_FILE, JSON.stringify(db, null, 2));
  }

  return {
    kind: 'json',
    getSetting(key, fallback) { return read().settings[key] ?? fallback; },
    setSetting(key, value) { const db = read(); db.settings[key] = String(value); write(db); },
    getCode(code) { return read().codes[code] || null; },
    hasCode(code) { return !!read().codes[code]; },
    insertCode(record) { const db = read(); db.codes[record.code] = record; write(db); },
    updateCode(code, patch) {
      const db = read();
      if (!db.codes[code]) return;
      Object.assign(db.codes[code], patch);
      write(db);
    },
    deleteCode(code) { const db = read(); delete db.codes[code]; write(db); },
    allCodes() { return Object.values(read().codes); },
    queryCodes(opt = {}) {
      const q = String(opt.q || '').trim().toUpperCase();
      const state = String(opt.state || '').trim();
      let list = Object.values(read().codes);

      if (q) {
        list = list.filter(c =>
          String(c.code).toUpperCase().includes(q) ||
          String(c.note || '').toUpperCase().includes(q)
        );
      }
      if (state && state !== 'all') {
        if (state === 'disabled') list = list.filter(c => c.disabled);
        else if (state === 'activated') list = list.filter(c => (c.activateCount || 0) > 0);
        else list = list.filter(c => (c.state || 'idle') === state && !c.disabled);
      }
      list.sort((a, b) =>
        (b.appliedAt || b.createdAt || '').localeCompare(a.appliedAt || a.createdAt || '')
      );

      const total = list.length;
      const size = Math.max(1, Math.min(200, opt.size || 20));
      const page = Math.max(1, opt.page || 1);
      const start = (page - 1) * size;
      return {
        total, page, size,
        pages: Math.max(1, Math.ceil(total / size)),
        list: list.slice(start, start + size)
      };
    },
    stats() {
      const all = Object.values(read().codes);
      const s = { total: all.length, idle: 0, pending: 0, confirmed: 0, rejected: 0, disabled: 0, activated: 0 };
      for (const c of all) {
        if (c.disabled) s.disabled++;
        const st = c.state || 'idle';
        if (s[st] !== undefined) s[st]++;
        if ((c.activateCount || 0) > 0) s.activated++;
      }
      return s;
    },
    count() { return Object.keys(read().codes).length; },
    hasConfirmCode(value) {
      return Object.values(read().codes).some(c => String(c.confirmCode || '') === String(value));
    },
    close() {}
  };
}

function safeParse(s) {
  try { return JSON.parse(s); } catch (e) { return null; }
}

// ---------------- 初始化 + 迁移 ----------------

const store = sqlite ? createSqliteStore() : createJsonStore();

/** 把旧的 data.json 迁移进 SQLite，迁移完改名备份 */
function migrateFromJson() {
  if (store.kind !== 'sqlite') return;
  if (!fs.existsSync(JSON_FILE)) return;
  if (store.count() > 0) return;   // 已有数据，不覆盖

  let old;
  try {
    old = JSON.parse(fs.readFileSync(JSON_FILE, 'utf8'));
  } catch (e) {
    console.warn('[db] 旧 data.json 无法解析，跳过迁移');
    return;
  }

  const codes = Object.values(old.codes || {});
  if (!codes.length) {
    fs.renameSync(JSON_FILE, JSON_FILE + '.bak');
    return;
  }

  for (const c of codes) {
    if (!c || !c.code) continue;
    store.insertCode({
      code: String(c.code).toUpperCase(),
      state: c.state || 'idle',
      disabled: !!c.disabled,
      createdAt: c.createdAt || new Date().toISOString(),
      activatedAt: c.activatedAt || null,
      lastActivatedAt: c.lastActivatedAt || null,
      activateCount: c.activateCount || 0,
      appliedAt: c.appliedAt || null,
      confirmedAt: c.confirmedAt || null,
      confirmCode: c.confirmCode || null,
      verifiedAt: c.verifiedAt || null,
      note: c.note || '',
      message: c.message || null,
      schedule: c.schedule || null,
       vipTier: c.vipTier || 'Member',
       vipGrantedAt: c.vipGrantedAt || null,
       vipExpiresAt: c.vipExpiresAt || null,
       serviceType: c.serviceType || null,
       preview: c.preview || null,
       previewViewedVersion: c.previewViewedVersion || 0,
       previewRefreshedAt: c.previewRefreshedAt || null,
       selectedPackage: c.selectedPackage || null,
       packageSelectedAt: c.packageSelectedAt || null,
       privateOrder: c.privateOrder || null,
       vipRequest: c.vipRequest || null
    });
  }
  if (old.settings?.adminPassword) {
    store.setSetting('adminPassword', old.settings.adminPassword);
  }
  fs.renameSync(JSON_FILE, JSON_FILE + '.bak');
  console.log(`[db] 已从 data.json 迁移 ${codes.length} 个激活码 → yuehui.db（原文件备份为 data.json.bak）`);
}

migrateFromJson();

module.exports = store;
