# MyApp / 约会令牌 — iOS IPA 工程

Windows 上写代码、云端出 IPA。SwiftUI + XcodeGen + GitHub Actions + Node 后台。

## 目录

```
ios-app/
├── project.yml                      # XcodeGen 工程定义（不要手改 .xcodeproj）
├── 需求实现说明.md                   # 需求→代码 逐条对照 + 验证记录
├── MyApp/
│   ├── MyAppApp.swift               # 入口 + 路由
│   ├── AppFlow.swift                # 状态机 + 轮询 + 激活/申请逻辑
│   ├── API.swift                    # 后台接口客户端（改 baseURL 即可）
│   ├── Models.swift                 # 数据模型（容错解码）
│   ├── Info.plist
│   ├── Components/
│   │   ├── LogoMark.swift           # Logo（无图时内置占位图形）
│   │   └── BrandBackground.swift    # 深色渐变背景 / 玻璃卡片 / 主按钮
│   ├── Views/
│   │   ├── SplashView.swift         # 开屏动画 3s
│   │   ├── ActivationView.swift     # 输入激活码
│   │   ├── PlanningView.swift       # 约会行程策划中 + 输入确认码
│   │   ├── WelcomeView.swift        # Logo 淡化主页 + 申请按钮
│   │   ├── WaitingView.swift        # 等待策划服务确认
│   │   └── ScheduleView.swift       # 行程（每项独立一页）
│   └── Assets.xcassets/
├── server/                          # Node 后台（SQLite 持久化，零额外依赖）
│   ├── server.js                    # API + 管理台接口
│   ├── db.js                        # 数据层（SQLite，无 node:sqlite 时自动降级 JSON）
│   ├── test_api.js                  # 85 项接口测试
│   ├── e2e_flow.js                  # 24 项端到端链路验证（激活→确认码→申请→确认→行程）
│   ├── package.json
│   ├── yuehui.db                    # 自动生成（SQLite）
│   └── public/index.html            # 管理台单页
├── scripts/
│   ├── build_ipa.sh                 # Mac 上一键打包
│   ├── make_cert_base64.sh          # 证书转 base64
│   ├── check_swift_balance.js       # 检查 Swift 文件括号配平
│   └── check_admin_js.js            # 检查管理台内联 JS 语法
└── .github/workflows/build.yml      # CI 出包
```

## 一、先跑后台

Windows 直接双击 `server/启动后台.bat`，会自动装依赖并启动。

手动启动：

```bash
cd server
npm install
npm start          # http://127.0.0.1:8787/admin/
```

默认密码 `admin123`。改密码两种方式：

- **管理台右上角「修改密码」**（推荐）：需输入原密码，新密码至少 6 位；改完所有已登录设备会被强制退出
- 环境变量：

```bash
# Windows PowerShell
$env:ADMIN_PASSWORD='你的密码'; npm start
# macOS / Linux
ADMIN_PASSWORD=你的密码 npm start
```

> 管理台改过的密码会写进数据库并优先于环境变量，忘记密码时删掉 `server/yuehui.db` 即可恢复默认。

进管理台 → 生成激活码 → 得到形如 `LM482915` 的激活码，同时自动配一个 **6 位数字确认码**。

**两道码，缺一不可**：

1. **激活码**（`LM` + 6 位数字）：App 开屏后输入。未在后台登记过的码一律提示「请输入正确的激活码」；正确则提示「激活令牌成功」
2. **礼宾确认码**（6 位数字）：申请提交后进入「等待礼宾确认」页，输入该码后才会转入等待状态；输错提示 incorrect

所以发给用户时要给两行：

```
LM482915
确认码：482915
```

管理台每行的「复制」按钮会把两行一起复制；「↻」按钮可重新生成确认码（旧码立即失效，需把新码发给用户）。

管理台支持两种生成方式：

- **批量生成**：填数量（1–50）+ 备注，点「+ 批量生成」，生成后下方会列出每组「激活码 + 确认码」，「复制全部」一次性复制发给用户
- **指定生成**：手填想要的码（可选），点「生成指定激活码」

列表支持搜索与分页：

- 顶部搜索框：按激活码或备注模糊匹配（输入即搜，260ms 防抖）
- 状态下拉：全部 / 未申请 / 待确认 / 已确认 / 已驳回 / 已激活 / 已停用
- 每页 20 条，底部翻页；右侧统计行显示总数、已激活、待确认、已确认、停用
- 「确认码」列直接显示该用户的确认码，并标记「待输入 / 已确认」
- 「VIP 等级」列可由后台手动调整：Member → Silver → Gold → Platinum → Diamond → Titanium；Silver 至 Diamond 有效 365 天，Titanium 永久
- 每行「复制」按钮复制「激活码 + 确认码」两行

跑接口自测：

```bash
# 先启动服务（密码需与 ADMIN_PASSWORD 一致，默认 test123）
node test_api.js   # 期望：85 通过, 0 失败
node e2e_flow.js   # 期望：24 通过, 0 失败（走一遍真实用户链路）
```

## 二、App 端

改 `MyApp/API.swift` 第 9 行的 `baseURL` 指向你的后台：

```swift
var baseURL = URL(string: "http://127.0.0.1:8787")!
```

真机调试时换成局域网 IP，如 `http://192.168.1.100:8787`。

## 三、出 IPA 的三条路

### 路线 A：GitHub Actions（免费）

1. 建仓库，push 本目录
2. Settings → Secrets and variables → Actions 添加：

| Secret | 内容 | 必需 |
| --- | --- | --- |
| `BUILD_CERTIFICATE_BASE64` | .p12 转 base64 | 是 |
| `P12_PASSWORD` | .p12 密码 | 是 |
| `KEYCHAIN_PASSWORD` | 任意字符串 | 是 |
| `BUILD_PROVISION_PROFILE_BASE64` | .mobileprovision 转 base64 | 是 |
| `APPLE_TEAM_ID` | 10 位 Team ID | 是 |

3. Actions → Build IPA → Run workflow，选 `ad-hoc`，跑完在 Artifacts 下载 `MyApp-ipa`

**没有开发者账号**：把 `project.yml` 里 `CODE_SIGNING_ALLOWED` 保持 `NO`，workflow 只做 `xcodebuild build` 产出未签名 `.app`，再用 Sideloadly / AltStore / TrollStore 侧载。

### 路线 B：Mac 云主机

```bash
brew install xcodegen
xcodegen generate
bash scripts/build_ipa.sh ad-hoc
```

### 路线 C：找有 Mac 的人跑一次

把 `ios-app/` 整个目录给他，跑 `bash scripts/build_ipa.sh`。

## 四、证书怎么来

需要 Apple Developer Program（$99/年）：

1. developer.apple.com → Certificates 建 iOS Distribution 证书 → 下载 .cer
2. 钥匙串导出 .p12 并设密码
3. Identifiers 建 App ID（bundle id 与 `project.yml` 一致）
4. Devices 注册测试机 UDID（ad-hoc 必需）
5. Profiles 建 Ad Hoc 描述文件 → 下载 .mobileprovision

然后 `bash scripts/make_cert_base64.sh cert.p12 profile.mobileprovision` 生成 base64 贴到 Secrets。

## 五、改包要点

| 要改 | 改哪 |
| --- | --- |
| bundle id | `project.yml` 的 `PRODUCT_BUNDLE_IDENTIFIER` + Apple 后台 App ID |
| 显示名 | `Info.plist` 的 `CFBundleDisplayName` |
| 版本号 | `project.yml` 的 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` |
| Logo | 真 Logo 已集成：`Assets.xcassets/logo.imageset/`（331×289 透明 PNG，@2x/@3x 齐全） |
| App 图标 | `Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`（1024×1024，无 alpha） |
| 后台地址 | `MyApp/API.swift` 第 9 行 |
| 开屏时长 | `SplashView.swift` 的 `asyncAfter(deadline: .now() + 3.0)` |
| 轮询间隔 | `AppFlow.swift` 的 `nanoseconds: 5_000_000_000` |
| 预置行程 | `server.js` 的 `DEFAULT_STEPS` |

## 六、上线前必做

- [ ] 管理台「修改密码」改成强密码（或设 `ADMIN_PASSWORD` 环境变量）
- [ ] `baseURL` 换 HTTPS 域名
- [ ] `Info.plist` 的 `NSAllowsArbitraryLoads` 改 `false`，用 `NSExceptionDomains` 白名单
- [ ] 后台加 HTTPS（Nginx / Caddy 反代）
- [ ] 核对 VIP 授予记录并定期备份 `server/yuehui.db`（SQLite 单文件，直接复制即可；建议停服务后复制或用 `sqlite3 yuehui.db ".backup"`）
- [ ] 管理台路径 `/admin` 加 IP 白名单或二次验证

## 七、常见问题

**Q：App 一直停在等待页？**
后台没点「确认行程」。进管理台，状态为「待确认」的行有「确认行程」按钮。

**Q：激活码提示不存在？**
App 端只会认后台已生成的码。去管理台确认该码存在且未被停用；输入时大小写不敏感（服务端已归一化），空格会自动去掉。

**Q：提交申请后一直停在「Concierge Confirmation」？**
说明还没输礼宾确认码。看管理台该行「确认码」列，把 6 位数字发给用户输入；若用户没收到，点该列的「↻」重新生成一个（旧码立即失效）。通过后 App 转入等待礼宾部确认，后台点「确认行程」即进入行程页。

**Q：用户重装 App，之前的确认码还要重输吗？**
不用。服务端记录了验证状态（`verified_at`），重新输入同一个激活码时会直接跳过策划页；本地也缓存了标记，断网冷启动同样能跳过。

**Q：确认码和激活码有什么区别？**
激活码是身份（谁在用），确认码是第二道口令（确认是本人）。两者都在后台生成、都由你发给用户，但确认码只有 6 位数字，便于口头或短信传达。

**Q：真机连不上后台？**
手机和电脑要在同一局域网，`baseURL` 用电脑的局域网 IP 不是 `127.0.0.1`；Windows 防火墙放行 8787 端口。

**Q：行程页显示「行程内容正在准备」？**
后台还没填行程，或填了但没保存。进管理台点「编辑行程」填写并保存。

**Q：忘记管理密码？**
删掉 `server/yuehui.db`（数据会一起清空），重启服务恢复默认 `admin123`。若只是想重置密码又想保留激活码，先用管理台导出或直接 `sqlite3 yuehui.db "SELECT * FROM codes"` 备份。

**Q：`yuehui.db-wal` 文件很大？**
WAL 模式下正常现象，服务正常退出（Ctrl+C 或关窗口）时会自动 checkpoint。异常断电后重启也会自动恢复。

**Q：从旧版升级，原来的 data.json 数据还在吗？**
在。首次启动新版时若发现 `data.json` 且数据库为空，会自动把全部激活码迁进 SQLite，并把原文件改名为 `data.json.bak`（迁移日志会打印条数）。
