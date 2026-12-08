# Vessel 开发指南

本文档描述 Vessel 的产品定位、架构约束、模块职责与开发约定。Vessel 是一款纯客户端 iOS 容器管理工具，通过 SSH / SFTP 直连服务器执行命令、管理 Docker 容器 / 数据库 / 文件；服务器端零安装，所有能力由 App 本地拼装命令远程执行。

## 1. 产品边界

- 内容模块固定为**容器 / 数据库 / 文件**三个，外加设置底座。不提供网站模块，也不依赖服务端 Agent。
- 不假设用户是 root：连接后自动探测权限（root / 免密 sudo / 普通用户），业务命令按权限自动加 `sudo -n`，结果按服务器缓存。
- 命令在服务器本地执行：数据库用服务器上的 `mysql`/`mariadb`/`psql`/`mongosh`/`redis-cli`，Docker 用 `docker`，文件用 SFTP + SSH 回退。App 不解析私有协议、不需要服务器装 Agent。
- 分发方式为侧载：正式 tag 产出未签名 IPA，用 AltStore / SideStore 安装。

## 2. 技术约束

| 项 | 值 |
|---|---|
| 语言 / UI | Swift / SwiftUI，iOS 26 Liquid Glass 设计语言 |
| 最低系统 | iOS 26.0 |
| Bundle ID | `ltd.lone.vessel` |
| 依赖（SPM） | swift-nio-ssh、swift-crypto、SwiftTerm |
| 凭据存储 | iOS 钥匙串，密码永不落明文、不进命令行 |
| 本地化 | 英文为源语言，String Catalog + 内置中文包 + 用户自定义包 |

## 3. 架构约定

以下约定是代码结构的组成部分，改动时需遵循。

1. **终端是底座，不是模块。** `ModuleID` 不含终端标识，SSH 终端恒可用；所有内容模块关闭时，App 进入全屏终端（合法终态）。设置页没有终端开关。
2. **关闭模块 = 关闭入口，不关闭能力。** 开关只决定模块是否出现在底部 Tab；底层能力（SSH、终端、文件浏览、通知、日志）恒可用。
3. **入口态 / 调用态分离。** 入口态模块作为 Tab 出现，拥有完整 UI；调用态被其他模块以能力 API 唤起，独立会话、注入上下文参数、不读写用户偏好、不污染单例导航栈。模块间互调唯一通道是 `ModuleCoordinator`。
4. **跨模块连接物理隔离。** 终端（保活会重连）、Docker、数据库各有独立 SSH 连接实例；终端重连会打断在途命令，共用连接会导致容器列表 / 数据库查询被掐断。
5. **所有远程命令**：外部输入必须 shell 引号转义；密码必须走环境变量，绝不拼进命令行。
6. **文件页保持系统原生 insetGrouped 大卡片。**
7. **终端右上角只保留一个圆形箭头重连按钮**；清屏走 Ctrl+L（byte 0x0C）。
8. **设置齿轮融入模块自己的 toolbar**，由环境注入控制显隐。
9. **支持 Dynamic Type**；卡片背景明显，左色条内缩在卡片内。
10. **图形语义**：✓ 表示操作完成 / 确认 / 选中，⌄ 表示收起 / 折叠面板，✕ 表示放弃表单操作。同类操作全 App 使用同一种图形。alert 确认弹窗的标准「取消」保留文字。

### 3.1 根形态

`App/ContentView.swift` 是唯一根视图，按启用的内容模块数量（不含恒开的设置）决定形态：

| 内容模块数 | RootMode | 表现 |
|---|---|---|
| 0 | `.terminalFocus` | 全屏终端 |
| 1 | `.moduleFocus(TabModule)` | 单模块全屏 |
| ≥2 | `.tabs` | 正常 TabView |

`ModuleVisibility`（单例，`App/TabRegistry.swift`）管理开关，持久化前缀 `ltd.lone.vessel.module.enabled.`。`ModuleID` 为 `docker` / `database` / `files` / `settings`，其中 `settings.isCore = true` 恒开。

### 3.2 可插拔机制

- 每个模块导出一个 `TabModule`（`Core/Navigation/TabModule.swift`）：类型擦除的 `view`、`configure` 启动钩子、`showsFloatingTerminal`、`isCore`、`settingsSection`。
- `TabRegistry.modules` 是全 App 唯一登记具体模块的地方。删除一个模块 = 删其目录 + 删注册表对应一行，项目仍可编译。
- 依赖方向：`功能模块 → 本层 Core → 根 Core`；平级模块互不依赖；App 层是唯一组装者。
- `SettingsTab.module.configure` 负责把 `SettingsServerSession` 注入根 Core 的会话单例。

### 3.3 设置入口的环境注入

`Core/Navigation/TabModule.swift` 定义 `openSettings` EnvironmentKey 与 `SettingsGearButton`：

- 入口态（单模块 / 纯终端）：根视图经 `focusView` 注入 `openSettingsAction`，模块齿轮出现在自己 toolbar 的 trailing。
- 多模块：设置已是底部 Tab，不注入。
- 调用态：调用方不注入，齿轮自动隐藏。

设置 sheet 必须挂在 `ContentView.body` 根视图，而非 `focusView` 内——后者随根形态切换被整体重建，sheet 挂里面会在切换时被重新 present，导致尺寸与圆角错乱。

### 3.4 跨模块调用态

`ModuleCoordinator`（单例，`App/TabRegistry.swift`）是所有跨模块互调的唯一通道，用 `ModuleCall` 枚举分发：

```
ModuleCall
├─ .files(FileOpenTarget)              → FileCallView          （文件浏览 / 选目录）
└─ .containerDetail(ContainerOpenTarget) → ContainerCallView   （容器详情）
```

- `@Published var activeCall` 是唯一出口，`ContentView` 只挂一个 `.sheet(item:)`。
- `ModuleCall.callView` 把 case→视图映射收在类型自身，App 核心分派始终是一行。
- 新增能力分两步：在 `ModuleCoordinator` 加 `XxxOpenTarget` 与 `openXxx(...)` API；在 `ModuleCall` 加一个 case 与 `callView` 分支。调用方只依赖 `ModuleCoordinator` 类型。
- 文件能力按 `FileOpenTarget.capability` 分级：`.select` 用于目录选择，`.browse` 用于只读浏览，`.manage` 用于完整文件操作（复用入口态 `FileBrowserView`，独立 `FileBrowserModel`，`isCallInstance=true` 禁写全局偏好）。
- 调用态约束：独立 Model 实例、不注入设置齿轮、不读写偏好、看完即走；连接加载都走带 epoch 校验的连接层。

### 3.5 事件钩子

`Core/Session/AppEventBus.swift` 定义 `AppEvent` 类型化事件（`.serverChanged(epoch:)` / `.containersChanged`），`emit(_:)` 统一切主线程投递。按当前服务器加载数据的视图订阅 `serverChanges()` 即可自动重载。事件钩子与连接代次分工：epoch 保证连接正确，事件保证数据及时。

## 4. 连接链路

三条物理隔离的 SSH 连接：

| 连接 | 文件 | 服务对象 |
|---|---|---|
| `SharedSSHConnection` | `Core/Session/` | 系统终端（保活复用） |
| `DockerSSHConnection` | `Docker/Core/` | Docker 业务 + 容器 exec 终端 |
| `DatabaseSSHConnection` | `Database/Core/DatabaseService.swift` | 数据库业务命令 |

- 三者都实现 `@MainActor protocol SSHConnectionProviding`：`ensureConnected(force:)` / `openShell()` / `openExecShell(command:)` / `closeShell()` / `disconnect()`。终端会话只依赖协议，注入不同连接即可服务不同场景。
- Docker / Database 连接遵循同一模板：`ensureConnected` 合并并发连接任务、按 `connectedServerID` 判复用、`performConnect` 读钥匙串凭据 → 建 `SSHSession` → 探测权限 → 替换旧 session。
- 权限探测：`id -u` 为 0 → `.root`；否则 `sudo -n true` 成功 → `.sudo`；否则 `.none`。结果按 `shared.privilege.<serverID>` 缓存，`run()` 自动加 `sudo -n` 前缀。
- 服务器上下文：`ServerSession`（根 Core）暴露 `defaultServer` / `currentServer`，具体 provider 由 `SettingsServerSession.install()` 注入。临时切换只影响当前进程。
- 连接代次：`currentServer` 每次实质变化，`refresh()` 递增 epoch。各连接记 `connectedEpoch`，复用前必须与 `connectionEpoch` 相等，否则强制重建；`TerminalSession` 记 `shellEpoch`。新增连接层务必沿用 epoch 校验。

`Core/SSH/SSHClient.swift` 的 `SSHSession.execute` 是并发安全的注册表广播：`gateRegistry` 管理在途请求，关连接时 `failAll()` 打断所有在途命令。`ExecCollector` 遇 `ExitStatus` 会延迟约 400ms settle + 空输出重试。

## 5. 模块职责

### 终端（底座）

- `Settings/Terminal/TerminalSession.swift`：全局单例会话，字节级收发。`TerminalByteBridge` 是线程安全字节桥 + 256KB 环形缓冲，支持视图重建回放；`reset()` 只清 buffer。
- `Settings/Terminal/TerminalView.swift`：SwiftTerm 终端仿真，右上角圆形箭头重连，Ctrl+L 清屏。
- 悬浮 FAB 在 `ContentView.swift`：可拖动定位，松手吸附边缘；拖动中用纯内存态 `fabLiveOffset`，松手一次性写盘。

### 文件

- SFTP v3 客户端与协议自实现（`Core/SFTPClient.swift`、`Core/SFTPProtocol.swift`），移动用 `SSH_FXP_RENAME`，复制 / 粘贴 read+write 递归，删除优先 SSH `rm -rf`（失败回退纯 SFTP）。
- `Browser/FileBrowserModel.swift`、`FileBrowserView.swift`：导航栈底 = 默认目录，单例 model 跨 Tab 存活，`.searchable` 挂每一级目录页。
- `Detail/FileDetailView.swift`：信息面板读 `/etc/passwd` 与 `/etc/group` 显示可读属主；文件夹用 `du -sk` + `find` 测真实占用。
- `Editor/TextEditorView.swift`：≤2MB 纯文本编辑，写回远端并失效缓存。
- `Core/Cache/FileCache.swift`：LRU 磁盘缓存，1GB 上限、淘汰到 800MB。

### Docker

- `Core/DockerService.swift`：封装 `docker ps/stats/images/compose/inspect/logs/top/exec/kill/rm` 等命令，用 `docker version` 探测可用性。
- `Core/DockerSSHConnection.swift`：专用连接 + 容器 exec 终端。
- `Containers/`：列表、卡片、双环 CPU/内存、详情页（按状态收敛按钮）、日志页；卷挂载点击 → `ModuleCoordinator.openFiles`。
- `Images/`、`Compose/`：镜像与 Compose 分段。Compose 真相来源是 yml，图形化编辑底层仍改 yml → `up`。

### 数据库

- `Core/DatabaseModels.swift`：`DatabaseKind`、`DatabaseConnection`（含 `source` / `containerID` / `inlinePassword`）、`DatabaseConnectionStore`、`DatabaseItem`、`QueryResult`、`ContainerCredentialStore`。
- `Core/DatabaseService.swift`：
  - `discoverContainerDatabases()`：`docker ps -a` 发现数据库容器，读环境变量取凭据，探测容器内真实客户端名，命令走 `docker exec`。
  - 库管理：列库（过滤系统库）、建库、建库带专属用户并授权、删库、改名。
  - 用户管理：列用户、建用户、删用户、改密、重置管理员口令（写凭据覆盖层）。
  - 数据浏览：列表、预览、执行、Redis value 读取；输出解析 TSV / JSON / Redis。
  - 密码走 `MYSQL_PWD` / `PGPASSWORD` / `REDISCLI_AUTH`。
- `DatabaseView.swift`：顶部切换「本地数据库 / 远程数据库」，详情页含实例管理区、SQL 查询（历史 / 导出 / 统计）、状态与进程、Web 管理界面跳转。
- Redis 特殊：db 是固定索引（0–15），不支持建 / 删 / 改名库；改密用 `requirepass` + `CONFIG REWRITE`；用户管理走 ACL。

### 设置

服务器管理（列表、默认 / 当前标注、编辑 / 删除、SSH 测试连接、凭证存钥匙串）、缓存管理、终端偏好、语言管理（`Settings/LanguageSettingsView.swift`）、模块管理。

## 6. 多语言

- 源语言为英文，源码 UI 字符串字面量均为英文，显示点包 `L10n.t("English")`（`Core/Localization/L10n.swift`）。含插值的动态串保留 `\(...)` 结构直接写英文模板，不包 `L10n.t`。
- `Core/Localization/LocalizationStore.swift`：单例查表（key=英文，value=当前语言译文，查不到回退英文）、切换、导入导出、iCloud 降级。切换即时生效，用 `revision` 作轻量刷新信号，不重建视图树。
- `BuiltinPacks.swift`：英文包 identity 与内置中文包。新增文案必须同步补中文包。
- 用户自定义包：JSON 结构 `{id,name,version,strings:{英文:译文}}`，可在设置页导入 / 导出 / 删除。自定义包 id 不能是 `en` / `zh-Hans`。
- iCloud 优雅降级：偏好走 `NSUbiquitousKeyValueStore`，自定义包镜像到 iCloud Drive；无 iCloud capability 时自动退回本地，不崩溃。
- 数据库服务里两条 SQL 的 `'管理员'` / `'普通用户'` 是查询返回值，不能翻译；状态判断的比较值随文案英文化，改一处要改全。

## 7. 设计规范

- 全部 SwiftUI + iOS 26 Liquid Glass；支持 Dynamic Type；优先使用系统原生组件（List insetGrouped、NavigationStack、`.searchable`、系统 alert）。
- 卡片背景明显、左色条内缩、运行状态配色一致；资源环用双环（CPU / 内存）。
- 系统级行为优先利用：如 TabView 嵌套 NavigationStack 的「点当前 Tab 回栈底」由系统 pop 实现，不写对抗系统的补丁代码。
- 图形语义见第 3 节约定。
- 涉及金额 / 涨跌遵循中国习惯（涨红跌绿、¥ 符号）。

## 8. 构建与发版

- 本地无 Swift 工具链，代码改动必须交给 CI 编译验证。
- `.github/workflows/build.yml`：推 `t*` / `v*` tag 触发，`macos-26`（Xcode 26 / iOS 26 SDK）构建。
  - `t*` → `testing` channel，pre-release；`v*` → 正式 release。
  - build number = `git rev-list --count HEAD`。
  - 产物：`Vessel-<version>-<UTC时间>-<channel>-unsigned.ipa`，发布到 GitHub Release 并上传 artifact。
  - CI 校验 Info.plist 的 `CFBundleShortVersionString` 与 tag 一致。
- 新增 Swift 文件时需同步修改 `Vessel.xcodeproj/project.pbxproj`：添加 FileReference、Group children、Sources build file，否则不参与编译。
