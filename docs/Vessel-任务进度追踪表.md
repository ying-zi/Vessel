# Vessel 任务进度追踪表（总账本）

> **维护约定**：每完成一项 → 把状态列 `⬜` 改为 `✅`，并在「完成版本」填入 tag。文档随版本持续更新，跨会话可见。
> **当前基线**：tag `t1.107.0`，版本 1.107.0 · **更新日期**：2026-11-29
> **本次交付**：t1.107.0 **品牌改名：LonePanel → Vessel + 新增 App 图标**。用户判断既然已收敛为容器管理工具、不再替代面板，旧名 LonePanel（Lone+Panel）不再贴合，改名 Vessel（船 / 容器，一语双关：装载容器的载体，呼应 Docker 集装箱）。源码全量改名：App 显示名、bundle ID `com.lone.vessel`、入口类型 `VesselApp`、工程/目录/scheme/入口文件名、所有持久化 key 前缀、缓存/上传/导出文件名、Docker 初始化集合、中英本地化文案；GitHub 仓库地址刻意保留。新增 AppIcon（深蓝渐变 + 三只错落集装箱 + 船体弧线，Pillow 绘制、无 alpha 通道），工程启用 AppIcon 编译设置。CI 产物与 Release 标题同步改名。改名与图标两轮 CI 均编译通过（run 46273278230 / 46273715829），最终图标修正版重新构建验证中。
> **本次交付**：t1.106.0 **项目收尾：移除网站模块，收敛为容器管理工具（只保留容器/数据库/文件三模块）**。用户拍板：网站涉及反代/SSL/域名/防火墙/安全太难，既然无法完全替代面板，就聚焦做容器管理工具。移除范围：Website 目录 4 个 Swift + 6 占位目录、TabRegistry（WebsiteTab.module + ModuleID.case website）、pbxproj（4 buildFile/4 fileRef/2 group/4 Sources）、本地化 39 个网站专用/孤儿 key；全仓零残留，836 在用 key 零缺失，容器/数据库/文件三模块原样保留。文档定位/铁律 11/能力边界均改写为容器管理工具，明确不再提议重做网站或上 Agent。
> **上一交付**：t1.105.0 **网站模块去面板假设（遍历容器挂载 + POSIX find，只依赖 Docker）**。用户原则：不能假设用户装了任何面板/系统/环境，追问读取来源是面板还是 OpenResty。核查确认已是「从 OpenResty 容器读、不碰面板」，但清理残留假设：删 `<挂载根>/vhost` 子目录硬编码（改 `configRoots()` 遍历容器全部挂载逐个递归 find，不按目录名打分），`find` 去 GNU 专有 `-printf/-maxdepth` 改 POSIX 原语（文件名在 Swift 侧取路径末段），清所有 1Panel 字样注释。**铁律补强：网站真相来源 = 容器挂载里的 nginx 配置，不认面板目录约定、不认 GNU 命令，只依赖 Docker 一个前提，其余能力缺失如实降级不伪造。**
> **上一交付**：t1.104.0 **网站模块前提修正：只支持容器化 OpenResty**。用户修正 t1.103.0 的「宿主机 nginx 路径」前提是错的——跟一般面板一样只支持容器化 OpenResty。拍板：配置从**容器挂载卷的宿主机路径**读（1Panel 做法）、多容器**自动选运行第一个**。实现：`WebsiteService.scanSites()` 改为 `docker ps --json` 找 openresty 镜像容器 → `docker inspect --json .Mounts` → `pickConfigMount` 打分选 conf.d/vhost 挂载 → 宿主机 find 配置 → 解析 + 证书到期（**关键坑**：配置里证书写容器内路径，用 `hostPath(forContainerPath:mounts:)` 按最长 destination 映射成宿主机路径 openssl 才读得到）。`WebsiteScanResult` 加 containerName/Image，UI 概览展示容器名。补 5 本地化 key。**铁律：网站真相来源是容器化 OpenResty 的挂载配置目录，认容器挂载不认宿主机散装 nginx 路径；S3-02 写入=改宿主机挂载文件+reload 容器。**
> **上一交付**：t1.103.0 **阶段 3 网站模块 S3-01 起步（只读站点列表+详情）**。用户拍板两条路线：Web 栈按 nginx/openresty（1Panel 标准栈）假设、S3-01 先只读跑通数据链路。核心认知：**网站没有统一命令（是「域名→目录→Web 配置」约定），App 无服务端 agent，做法取决于服务器装了什么**——前提选错整个配置读写层要推倒。实现：① `WebsiteSSHConnection`（独立 SSH 连接，epoch 校验+权限探测+sudo 包装+并发合并，与终端物理隔离）；② `WebsiteModels.swift`（WebsiteSite/SSLStatus/ConfigParser 纯函数解析 server 块）；③ `WebsiteService.scanSites()`（探测 Web 栈→找 vhost 配置根 5 候选→find 列配置→cat+解析→openssl 探测证书到期→去重排序）；④ `WebsiteView`（替换占位符，列表+push 只读详情+⋯ 复制）。全程只读零写入，单文件失败不影响全局、证书读不到如实标未知。补 33 本地化 key 双写，0 缺失。
> **上一交付**：t1.102.0 **弹层图标与按钮顺序全 App 统一**。用户截图指出「编辑服务」弹层右上角胶囊里 ⌄ 在左、⋯ 在右（与其他弹层相反），且 ⋯ 有的三点、有的圈三点。根因：t1.101.0 新 sheet 的 ⌄ 由调用方外层 toolbar 加、⋯ 在编辑器内层 toolbar，两个独立 toolbar 各自 add topBarTrailing，外层排到左边——**铁律：同一弹层的 ⋯ 与 ⌄ 必须在同一 `.toolbar` 内声明，⋯ 在前 ⌄ 在后**。修复：⌄ 下沉进编辑器自身 toolbar（⋯ 之后），移除调用方外层 toolbar；全 App 清除 6 处 `ellipsis.circle` 统一为 `ellipsis`（三点，保留 `.font(.title3)`）。审计全部 8 处 DismissChevron + 全量 ellipsis 无遗漏。
> **上一交付**：t1.101.0 **改配置入口统一到容器详情页（表单去重）**。用户观察编排页「图形化编辑」与容器详情页「重建容器」像同一表单、问能否统一——事实澄清：**两者不同源**（编排读 `compose config --format json` 写回 yml→up；重建读 inspect 拼 `docker run`，仅几段 UI 视觉重合），且容器详情页原本对编排容器不显示编辑入口。用户拍板：编排页移除图形化编辑只留纯 YAML；容器详情页编排容器补「单 service 图形化编辑」，底层仍改 yml→up（守「真相来源是 yml」红线）。实现：① `ComposeVisualEditorView` 去 private + 加 `focusService` 参数（只显示/写回该 service，root 保留完整字典、其余 service 原样不动）；② 编排页删图形化入口与 sheet；③ 容器详情页编排容器显示「Edit compose settings」，`prepareComposeEdit()` 从 inspect labels 取 project/service/config 路径（缺失时回退 compose ls 按项目名匹配），成功后 refresh + 退回列表；非编排容器维持原重建表单。补 5 本地化 key 双写校验通过。**认知：「入口统一」≠「执行路径统一」——入口收拢到容器详情，但编排容器改配置必须走 yml（原地重建会脱离编排且被下次 up 覆盖）。**
> **上一交付**：t1.100.1 **编排图形化编辑（容器管理弱项补齐）**。用户对比 1Panel 指出容器管理图形化太弱——改端口/重启规则只能在编排手改 yml、看不到怎么改；质疑「App+裸服务器」是否做不到。摸底结论：**技术做得到，是规划取舍**——图形化表单字段（ContainerCreateSpec）、inspect 反向填充、表单→yml 生成三块拼图早已具备，唯独缺 yml→表单解析层；此前因 compose down 删容器 bug 定下「真相来源是 yml」铁律，把编排做成纯 yml 编辑，欠下好用性。用户拍板：做 yml↔表单双向编辑 + 表单只管常见项（镜像/重启/端口/挂载/env/网络）、复杂项（healthcheck/deploy 等）留 json 不碰 + 多 service 全支持 + 对齐 1Panel（变量展开固化实值、注释不保留）。实现：`ComposeServiceForm` + `ComposeConfigForm`（docker compose config --format json → JSONSerialization 解析出表单；写回只替换认识字段、其余键原样保留）；`DockerService.fetchComposeConfigJSON`（展开变量）+ `saveComposeConfigJSON`（**备份→写→config -q 校验→失败回滚→up -d**，绝不写坏 yml）；`ComposeVisualEditorView`（按 service 分组的可编辑卡片 + 复杂项只读列出），编排详情页加「图形化编辑」入口，保留纯 yml 编辑为高级入口。补 20 个本地化 key 双写。**⚠️ 图形语义铁律：✓完成 / ⌄收起 / ✕取消，同类操作全 App 同款图形，alert 例外保留文字。**
> **交付约定（用户明确，2026-11-27）**：每轮构建只通过 present_files 交付**当前版本那一个 IPA**，不再累积/展示历史产物。每次发新版本前先删掉工作区里的旧 IPA（保留最新 2 版作回退即可），并清理临时 HTML 预览等调试产物。用户本机不需要的历史包不要发。
> **状态图例**：`✅` 已完成 ｜ `🔄` 进行中 ｜ `⬜` 待办 ｜ `⏸` 暂缓（依赖前置）
> **配套文档**：`Vessel-代码审查与项目规划-20261127.md`（审查+1Panel对标）、`Vessel-后续任务前瞻规划与风险规避-20261127.md`（联动避坑）、仓库内 `AI_README.md`（架构与版本）

---

## 总进度概览

| 阶段 | 内容 | 任务数 | 已完成 | 状态 |
|---|---|---:|---:|---|
| 阶段 0 | 稳定性清理（P0/P1 + 地基） | 8 | 8 | ✅ 全部完成 |
| 阶段 0.5 | 系统级钩子地基（能力+事件） | 6 | 6 | ✅ 全部完成 |
| 阶段 1 | 容器模块补齐（含容器转编排闭环） | 8 | 8 | ✅ 全部完成 |
| 阶段 2 | 数据库模块补齐 | 5 | 5 | ✅ 已完成 |
| 阶段 3 | 网站模块从零开发 | 7 | 1 | ❌ 已放弃（t1.106.0 移除，S3-01 曾完成） |
| 阶段 4 | 跨模块联动 | 4 | 0 | ❌ 取消（随定位收敛） |
| 阶段 5 | 长期对标 1Panel V2 | 5 | 0 | ❌ 取消（不再对标面板） |
| 技术债 | P2/P3 安全与体验加固 | 10 | 0 | ⬜ 择机穿插 |
| **合计** | | **53** | **27** | **收尾期：容器/数据库/文件三模块打磨** |

> **注（t1.106.0）**：项目定位已从「对标面板」收敛为「容器管理工具」。阶段 3/4/5 均为旧规划，已作废；S3-01 的代码已全部移除，完成数从 28 回退为 27（阶段 3 的 1 项不再计入）。后续不再扩张模块，专注打磨容器 / 数据库 / 文件三模块。

---

## 阶段 0 · 稳定性清理 ✅ 全部完成（tag t1.77.0）

| 编号 | 任务 | 状态 | 完成版本 |
|---|---|:---:|---|
| S0-01 | Redis 命令 quote 修复（P0-1，逐 token quote + ACL 密码转义） | ✅ | t1.77.0 |
| S0-02 | SFTP 移动软链数据丢失修复（P0-2，未保真复制绝不删源） | ✅ | t1.77.0 |
| S0-03 | 连接代次 ServerSession.connectionEpoch（切服统一失效重建） | ✅ | t1.77.0 |
| S0-04 | FileCache 覆盖写自删修复（P1-2） | ✅ | t1.77.0 |
| S0-05 | SSHSession.close 幂等 + 异步 shutdown（P1-3，防死锁） | ✅ | t1.77.0 |
| S0-06 | Docker/Database 错误反馈全线补齐（P1-4~7，错误不再被吞/误报） | ✅ | t1.77.0 |
| S0-07 | 数据库成功消息本地化（P2 部分） | ✅ | t1.77.0 |
| S0-08 | ModuleCoordinator 升级通用 ModuleCall 路由总线 + 容器详情接口 | ✅ | t1.77.0 |

## 阶段 0.5 · 系统级钩子地基 ✅ 全部完成（tag t1.78.0 / t1.78.1）

| 编号 | 任务 | 状态 | 完成版本 |
|---|---|:---:|---|
| H-01 | 事件钩子 AppEventBus（serverChanged / containersChanged） | ✅ | t1.78.0 |
| H-02 | 切服后容器/镜像/Compose/容器调用态清空重载 | ✅ | t1.78.0 |
| H-03 | ModuleCall.callView 视图分派内聚（ContentView 一行分派） | ✅ | t1.78.0 |
| H-04 | FileCallCapability 能力分级（.select/.browse/.manage） | ✅ | t1.78.1 |
| H-05 | 目录选择进入子目录后可返回上一级 | ✅ | t1.78.1 |
| H-06 | 容器卷挂载点完整文件管理（FileManageCallView） | ✅ | t1.78.1 |

## 阶段 1 · 容器模块补齐 ✅ 全部完成（8/8）

| 编号 | 任务 | 状态 | 完成版本 |
|---|---|:---:|---|
| S1-01 | 容器终端 Console（进容器执行命令，复用 TerminalSession） | ✅ | 早期版本 |
| S1-02 | 资源统计（docker stats 解析：内存/CPU/网络/磁盘IO） | ✅ | 早期版本 |
| S1-03 | 镜像管理增强（拉取 / 打标签 / 导出 / 导入） | ✅ | t1.79.0 |
| S1-04 | 网络 / 存储卷列表与管理 | ✅ | t1.80.2 |
| S1-05a | 命令行创建容器（粘贴单条 docker run 原样执行 + Docker 菜单汉堡化） | ✅ | t1.81.0 |
| S1-05b | 编排模板（5 内置模板 + 编辑 yml + base64 写服务器 + 部署） | ✅ | t1.82.0 |
| S1-05c | 仓库 Registry（登录/退出 + 诊断密码打码 + HTTP 仓库手动指引） | ✅ | t1.83.0 |
| S1-06 | 容器转编排闭环：详情「从该容器创建编排模板」→ inspect 反向生成 yml 草稿（单容器/明文/自动重命名）→ push 通用编辑器 → 部署切编排分区。ComposeTemplateEditView 重构为通用 ComposeEditorView（模板+草稿共用）；新增 AppEvent.composeDeployed。原容器不受影响（省略 container_name + -compose 后缀） | ✅ | t1.87.0 |

## 阶段 2 · 数据库模块补齐 🔄（2/5）

| 编号 | 任务 | 状态 | 完成版本 |
|---|---|:---:|---|
| S2-01 | Redis 功能完整化（改密码 / 配置 / 持久化 RDB-AOF）※quote 已在 S0-01 修 | ✅ | t1.85.0 |
| S2-02 | 可视化数据浏览（表列表 → 表结构 → 数据预览 SELECT * LIMIT） | ✅ | t1.86.0 |
| S2-03 | SQL/命令执行页升级：执行历史 + 结果导出 TSV/CSV + 耗时行数统计（放弃复用 TerminalView，改打磨 QueryView） | ✅ | t1.97.1 |
| S2-04 | MySQL/PG 服务器状态 + 进程列表 + 慢查询探测（Redis 配置与远程连接管理 t1.85 已有） | ✅ | t1.98.0 |
| S2-05 | Web 管理界面跳转（远程连接手填 http(s) URL → 系统 Safari 打开）+ 编辑入口补齐 | ✅ | t1.99.1 |

## 阶段 3 · 网站模块从零开发 ❌ 已放弃（t1.106.0 全部移除）

> **放弃原因（用户拍板）**：网站涉及反向代理、SSL 证书、域名绑定、防火墙、安全，是一整个运维领域，与纯 SSH 客户端形态不匹配；既然注定无法完全替代面板，就收敛为容器管理工具，聚焦容器 / 数据库 / 文件三模块。S3-01 曾开发完成（只读站点扫描），t1.106.0 已把其代码 / 注册 / pbxproj / 本地化全部删除，全仓零残留。下列任务永久作废。

| 编号 | 任务 | 状态 | 完成版本 |
|---|---|:---:|---|
| S3-01 | 骨架：网站列表 + 只读详情 | ❌ 已移除 | 曾 t1.105.0 |
| S3-02 | 静态网站：创建 + 基本配置 | ❌ 作废 | — |
| S3-03 | 反向代理：代理站点创建 + 配置 | ❌ 作废 | — |
| S3-04 | HTTPS / 证书：证书管理 + 到期提醒 | ❌ 作废 | — |
| S3-05 | 运行环境建站（PHP / Node / Java） | ❌ 作废 | — |
| S3-06 | 关联数据库 + 网站备份 | ❌ 作废 | — |
| S3-07 | 一键部署（WordPress / Halo） | ❌ 作废 | — |

## 阶段 4 · 跨模块联动 ⬜（0/4，贯穿始终）

| 编号 | 任务 | 状态 | 完成版本 |
|---|---|:---:|---|
| L-01 | 建站时建库（网站创建页调数据库 createDatabase 调用态） | ⬜ | — |
| L-02 | 网站关联数据库（associatedDBID，备份连带库） | ⬜ | — |
| L-03 | 容器部署网站（反代目标从容器端口选，走 ContainerOpenTarget） | ⬜ | — |
| L-04 | 统一备份中心（网站 + 数据库 + 配置集中备份恢复，可选） | ⬜ | — |

## 阶段 5 · 长期对标 1Panel V2 ⬜（0/5）

| 编号 | 任务 | 状态 | 完成版本 |
|---|---|:---:|---|
| F-01 | 应用商店（一键安装 WordPress / MySQL 等） | ⬜ | — |
| F-02 | 计划任务（定时备份、定时命令） | ⬜ | — |
| F-03 | 主机监控（CPU/内存/磁盘/网络实时图表） | ⬜ | — |
| F-04 | 多服务器管理增强（主从、分组，底座已有雏形） | ⬜ | — |
| F-05 | SSL 证书集中管理 | ⬜ | — |

## 技术债 / 安全加固（P2/P3，择机穿插，0/10）

| 编号 | 任务 | 状态 | 完成版本 |
|---|---|:---:|---|
| D-01 | HostKey 校验（当前接受任意密钥，有中间人风险） | ⬜ | — |
| D-02 | execute 超时关闭子通道（防通道泄漏累积） | ⬜ | — |
| D-03 | 交互通道 ready 加超时（防服务器不回帧永久挂起） | ⬜ | — |
| D-04 | 权限探测吞错误修复（try? 混淆超时/非 root） | ⬜ | — |
| D-05 | 敏感信息打码（环境变量 PASSWORD/TOKEN/SECRET 不进诊断面板） | ⬜ | — |
| D-06 | 删除远程连接加二次确认（同时删 Keychain 不可恢复） | ⬜ | — |
| D-07 | iCloud 同步开关漏洞（关闭后仍被 KVS 覆盖） | ⬜ | — |
| D-08 | 并发双请求合并（DB 的 onChange + onAppear 双触发） | ⬜ | — |
| D-09 | Docker 错误分类修复（not found 误判为 permissionDenied） | ⬜ | — |
| D-10 | Keychain/缓存小问题（delete 结果反馈、语言包切换清旧 JSON） | ⬜ | — |

---

## 下一项行动

**项目已进入收尾期（t1.106.0）** —— 用户拍板移除网站模块，收敛为「容器管理工具」，只保留容器 / 数据库 / 文件三模块 + 设置底座。阶段 3/4/5（网站、跨模块联动、对标 1Panel）全部作废，不再扩张模块数量。**后续方向：打磨现有三模块的逻辑、文案、入口与 UI 一致性，按上架 App Store 标准逐个查漏补缺。** 不要再提议重做网站模块或做服务端 Agent——用户已明确放弃这条路。

**t1.97.1 交付要点 / 方向决策**：用户拍板——**放弃「复用 TerminalView 做全屏 SQL 终端」**。摸底发现 `TerminalView` 与 `TerminalSession`（pty 交互字节流）强耦合，而数据库执行走 `DatabaseSSHConnection`（exec 一次性命令 + `QueryResult` 结构化表格），两者通道模型不匹配；硬套要么伪造假 session（hack）、要么新开 mysql/psql 交互 shell 走 pty（等于从零造会话层），且输出变 ANSI 文本、丢掉现有结构化表格——体验倒退。故 S2-03 改为打磨 `QueryView`，三项增强：① **执行历史**——`QueryHistoryStore`（UserDefaults，50 条上限，同连接+同语句去重），⋯ 菜单进 sheet 分「当前连接/其他连接」两区，点选回填、滑动删除、清空二次确认；**只存语句与元信息（连接 id+名/库/耗时/行数/成败），绝不写密码或凭据**；② **结果导出**——TSV/CSV 写临时文件走 `SharePresenter`（LanguageSettingsView 内，本版把 private 放开为 internal 供跨文件复用），CSV 字段含逗号/引号/换行时用双引号包裹+内部引号加倍；③ **耗时与行数统计**——`QueryResultStatsView` 显示「N 行 · N 毫秒」，执行前后计时。**UI 铁律**：复制入口从平铺收进 ⋯（右上只 ⋯ + ⌄ 关闭）；新增 11 个本地化 key 双写（Delete 已存在），校验 0 缺失、重复 key 仅历史 OK。

**S1-06 交付要点（t1.87.0）**：用户拍板三决策——单容器 / 环境变量明文 / 自动重命名。① DockerInspectInfo 扩展解析字段（容器名/命令/入口点/工作目录/user/hostname/networkMode/privileged/capAdd/labels/healthcheck，既有字段不动）；② ComposeGenerator 反向生成 yml（**刻意省略 container_name** → compose 以 `<project>-<service>-1` 命名新容器从根上避免撞名；项目名 `<name>-compose`；明文环境变量用 KEY:"value" + 转义；无法还原项如 healthcheck/自定义网络写注释 + warnings）；③ DockerService.generateComposeDraft（读 inspect + 本地生成，纯能力）；④ ComposeTemplateEditView 重构为通用 `ComposeEditorView`（模板/草稿共用，目录选择自承载 folderPicker，部署后导航交 onDeployed）；⑤ 容器详情入口「从该容器创建编排模板」用 **push**（独立任务范式——用户明确：编排完成后不需返回容器详情，区别文件夹选择的 sheet 附属动作），新增 `AppEvent.composeDeployed`，DockerView 收到后切编排分区 + 清导航栈 + 刷新。**交互铁律新增：独立完整任务用 push，附属动作（选完要带结果返回继续）才用 sheet。**

**S2-01 交付要点（t1.85.0）**：①修复 Redis 改密码中文环境必失败 bug——`resetAdminPassword` 用 `L10n.t("OK")` 判断 CONFIG SET 返回，中文包变「确定」而 redis-cli 返回固定英文 `OK`，改为固定英文匹配；②DatabaseService 新增 `fetchRedisConfig`（CONFIG GET 白名单逐项读取 + INFO ALL 状态 + 推断持久化模式，requirepass 只探测是否设置不返回明文）、`setRedisPersistence`（RDB/AOF/none 切换，固定字面量命令，成功后 CONFIG REWRITE）、`runRedisSave`（BGSAVE/BGREWRITEAOF）；③新建 RedisConfigView（放 DatabaseView.swift 同文件，免改 pbxproj）：状态摘要 + 持久化模式 Menu 切换（二次确认）+ 只读配置 + ⋯ 菜单放刷新/保存，InstanceAdminSection 加入口（仅 Redis 显示）。新增中文译文 42 key，无重复 key。

**顶部操作统一规则（用户明确，全 App 遵守）**：左边 = 分类 / 筛选 / 返回（如 Docker 左上汉堡只放分区切换）；右边 = 所有操作 + 搜索，且**与文件模块完全一致：右上角只放 ⋯ 更多菜单（所有操作都收进去，不额外平铺任何图标）+ 设置齿轮，搜索放大镜由系统 .searchable 提供**。t1.82.1 已把 Docker 平铺的加号/视图切换/模板入口全部收进 ⋯；t1.84.0 修复编排页缺 `.searchable` 导致右上角结构不统一（现五分区均有搜索）。**关键：Docker 每个分区子视图都必须有 `.searchable` + `.searchToolbarBehavior(.minimize)`，缺一个就会在切换时右上角图标结构不一致。** 新模块与改版一律按此，勿再平铺图标、勿把操作塞进左侧。

**动手前检查清单**（沿用前瞻规划文档第 4 节）：
- [ ] 命令全部经 `DockerSSHConnection.run()`（带 epoch 校验 + 权限包装 + 重连重试）
- [ ] 订阅 `serverChanges()`，切服先清空旧数据再拉
- [ ] 变更成功点广播 `containersChanged`（如卷/网络变动影响容器）
- [ ] 失败给人话提示、Result 消费，绝不 `_ = await` 丢弃或失败时 dismiss
- [ ] 仓库地址/用户名/密码、命令等外部输入 shell quote + 校验；密码不进诊断面板
- [ ] 创建/删除等破坏性操作有二次确认
- [ ] UI 沿用统一规范（右上角只有 ⋯ 更多菜单+设置齿轮、所有操作收进 ⋯ 不平铺、chevron.down 关闭、独立 ToolbarItem、单/多模块双形态）
- [ ] 新增文案走 `L10n.t/f` 并补 zhHans 译文、无重复 key
- [ ] 新 Swift 文件加入 pbxproj（BuildFile / FileReference / group / Sources 四处）

---

**t1.91.0 交付要点 / 边界铁律**：**编排只编排由编排创建的容器**；其他方式（docker run 等）创建的容器不在详情页提供原地编辑，想转编排走已有的「从该容器创建编排模板」入口（刻意保留，勿删）。一句话：**改配置只改 yml，容器详情只做运行态操作 + 转编排，不做原地重建编辑。** 用户拍板——编排的真相来源是 yml，非编排创建的容器做"原地重建编辑"不理想，**去掉这个选项，编辑能力只留在编排详情页**。① `ContainerDetailView` 删"编辑容器"按钮 + `prepareEdit` + `editSpec` sheet + `ContainerEditDraft`，但按"关入口不关能力"保留 `recreateContainer` / `ContainerCreateView.EditContext` / `ContainerCreateSpec.from(inspect:)`；② `ComposeProjectDetailView` 的 yml Section 加 `Edit compose file` 入口，`.sheet` 承载 `ComposeEditorView(existingConfigPath:)`（模态不加深层级），覆盖原文件 + `up -d`，不广播 `composeDeployed`，保存后关 sheet + reload；③ 编排页仍无 down/stop/restart/delete（down 删容器致命 bug 的防线不撤）。新增本地化 1 key（Edit and redeploy…footer），中英双补。

**t1.92.0 交付要点**：用户拍板把「重建容器」入口按容器来源分流——t1.91 砍掉入口后可视化表单成了死代码，此轮复活：① `DockerContainer.isComposeManaged` 读 `docker ps` 的 Labels 判断是否含 `com.docker.compose.project=`；② 编排容器详情页不显示重建入口（改配置去编排页改 yml），非编排容器才显示「重建容器」按钮，复用 `prepareEdit` → `ContainerCreateSpec.from(inspect:)` → `ContainerCreateView` 编辑模式 → `recreateContainer`；③ 底层能力（recreateContainer / EditContext / from(inspect:)）t1.91 就保留着，此轮只是重新接回入口，无死代码。关键认知：**可视化编辑走 docker run 不带 compose 标签，不会把普通容器变编排容器；编排容器经它重建反而脱编排——转编排唯一路径是「从该容器创建编排模板」+ compose up**。

**t1.93.0 交付要点**：用户反馈截图——① 编辑 Compose 浮层右上角缺关闭箭头：`ComposeProjectDetailView` 的 sheet 里用 `NavigationStack` 包 `ComposeEditorView` + 右上角 `DismissChevronButton`（chevron.down），只动 sheet 调用处不影响 push 流程。② 编排详情页加「保存为编排模板」按钮，用户拍板放详情页、模板并入现有编排模板列表：`ComposeTemplate` 加 Codable+isCustom、新建 `ComposeTemplateStore`（同文件免改 pbxproj，UserDefaults 持久化、同名覆盖）、详情页 alert 命名保存、`ComposeTemplateView` 加「我的模板」Section（可编辑部署+删除）。模板跟 App 本地走不跟服务器。新增 9 本地化 key 双补。

**t1.94.0 交付要点**：用户发现模板里 `${VAR}` 仍是变量、直接部署还原不了原容器（缺 `.env` 会把变量解析成空串）。拍板方案 A——**保存为模板 = 存快照**：保存时用 `docker compose config` 展开变量成当前实值，从模板部署一键还原；想改就在编辑器里改 yml。① `DockerService.renderComposeConfig`（compose config，取 stdout，空输出判失败）；② 详情页 Save 按钮异步化 `saveTemplate()`：成功存快照 + 动态提示，失败降级存原始 yml + 如实告知；③ 新增 4 本地化 key 双补。**铁律：编排模板的真相来源是 `.env`，快照把它固化成实值，部署不再依赖 .env。**

**t1.95.0 交付要点**：上架级全 App 交互审计 + 全修（18 项）+ 翻译模板体检。高危 2 项：SQL 执行前破坏性关键词确认、库重命名改为「迁移并替换」+ 风险警告 + 二次确认。中危 8 项：编排模板正名「以此容器新建编排项目」且仅非编排容器显示、卡片主操作失败提示、网络 Driver 去 host/none、连接/仓库登出确认、Redis 文案、新服务器凭证校验、排序菜单文案、调用态文案区分、剪贴板一致性、预览提示本地化。低危 5 项：Stop 图标、Registry 关闭⌄、诊断文案、FAB 文案（终端工具栏保留，属刻意设计）。语言文档纠偏 + 语言包覆盖/删除确认。翻译体检补 27 个缺失译文（BuiltinPacks + xcstrings 双写），重复 key 仅历史 OK。**铁律：危险操作必须二次确认且如实告知；"模板"专属模板库。**

**t1.96.0 交付要点**：用户拍板——容器详情页撤掉「以此容器新建编排项目」，改到「编排模板」页新增「从已有容器创建模板」。只列非编排容器（编排容器已有 yml、走详情页快照质量更高），选中反向生成草稿→保存页改名/编辑/看 warnings→存入「我的模板」。边界：编排容器存模板走编排详情页快照，非编排容器反向生成，两条路径互斥。补 6 个本地化 key。

**t1.98.0 交付要点 / 范围收窄**：用户拍板——S2-04 里 Redis 配置/状态（t1.85 已做）、远程连接管理（CRUD+测试+客户端探测已有）均不重复做，实质只补 MySQL/PG 状态页。① `DatabaseStatusSnapshot` 模型（状态项/进程表/慢查询探测结果）；② `DatabaseService.fetchDatabaseStatus`：MySQL 走 `information_schema.GLOBAL_STATUS`（MySQL 8 移除该表时回退 `SHOW GLOBAL STATUS`）+ `SHOW FULL PROCESSLIST`，PG 走 `version()`/`pg_stat_activity`/`pg_database`，全部只读、固定 SQL、无外部输入；③ 慢查询**降级设计**——MySQL 先读 slow_query_log 开关再试读 mysql.slow_log（默认 log_output=FILE 无表），PG 探测 pg_stat_statements 扩展（默认不装），探不到给如实的开启/安装指引而非伪造成功；④ `DatabaseStatusView` 挂 `InstanceAdminSection`，容器实例与远程连接共用入口、仅 MySQL/PG 显示，与 Redis 配置页并列。补 16 个本地化 key 双写，校验 0 缺失。

**t1.99.0 / t1.99.1 交付要点（阶段 2 收官）**：t1.99.0 S2-05 Web 管理界面跳转——用户纠正「打开 URL」非服务端部署，拍板系统 Safari（SFSafariViewController）+ 远程连接手填 http(s) URL + 不做 SSH 隧道；`DatabaseConnection` 加 webURL（迁移兼容）+ validWebURL 校验，仅远程连接详情显示入口。t1.99.1 补齐老连接编辑入口（详情页 ⋯ →编辑连接；conn 从 let 快照改 store 实时派生，保存即刷新）。阶段 2 数据库模块 5/5 完成。

**t1.100.1 交付要点 / 容器图形化补齐**：用户对比 1Panel 质疑容器管理太弱（改端口/重启只能手改 yml），核心判断——**不是做不到，是规划取舍**：图形化能力拼图（表单/反向填充/yml 生成）早具备，缺 yml→表单解析层；当初因 compose down 删容器 bug 定「真相来源是 yml」把编排做成纯文本，欠下好用性。用户拍板四项：双向编辑 + 表单只管常见项（复杂项留 json 不碰）+ 多 service 全支持 + 对齐 1Panel（变量固化实值、注释不保留）。实现：① `ComposeServiceForm`/`ComposeConfigForm`——`docker compose config --format json` 经 JSONSerialization 解析成表单，写回只替换认识字段、其余原样保留；② `DockerService.fetchComposeConfigJSON` + `saveComposeConfigJSON`（**备份→写→config -q 校验→失败回滚→up -d**，写坏即还原，绝不留坏 yml）；③ `ComposeVisualEditorView` 按 service 分组卡片 + 复杂项只读列出，编排详情页加「图形化编辑」入口（纯 yml 编辑保留为高级入口）；④ ⋯ 菜单收敛（Reload/保存），右上 ⌄ 关闭。补 20 本地化 key 双写，0 缺失。

*t1.101.0 交付要点 / 改配置入口统一**：编排页移除图形化编辑只留纯 YAML；容器详情页编排容器补单 service 图形化编辑（`focusService` 参数过滤 + inspect labels 解析 project/service/config 路径），底层仍走改 yml→up，非编排容器维持 `docker run` 重建。两份表单不同源，只是视觉重合——「入口统一」不等于「执行路径统一」，守「真相来源是 yml」铁律。

*t1.102.0 交付要点 / 弹层 UI 统一**：用户截图指出编辑服务弹层 ⌄ 在左 ⋯ 在右（反了）、⋯ 图标三点/圈三点混用。根因——⌄ 与 ⋯ 分处内外两层 toolbar，外层 topBarTrailing 排到左边；**铁律：⋯ 与 ⌄ 必须在同一 `.toolbar` 内、⋯ 在前 ⌄ 在后**。修复：⌄ 下沉进编辑器自身 toolbar，移除调用方外层 toolbar；全 App 6 处 `ellipsis.circle` → `ellipsis`（三点）。审计 8 处 DismissChevron + 全量 ellipsis 无遗漏。

*t1.103.0 交付要点 / 网站模块起步**：Web 栈按 nginx/openresty 假设 + 先只读列表详情。独立 `WebsiteSSHConnection` + `WebsiteConfigParser`（解析 server 块 server_name/root/listen/ssl_certificate/proxy_pass）+ `WebsiteService.scanSites`（5 候选 vhost 路径 + openssl 证书到期）+ `WebsiteView`（列表 + push 只读详情 + ⋯ 复制）。全程只读零写入，单文件失败不影响全局、证书读不到标未知。补 33 本地化 key（`Basic info` 复用已有 `Basic Info`）。**铁律：网站无统一命令、App 无服务端 agent，Web 栈前提必须先确认；配置读写层依前提而定，前提错则全盘重写。**

*本表为动态总账，随每次交付同步更新。最后更新：2026-11-29，基线 t1.107.0（品牌改名 Vessel + App 图标；保留容器/数据库/文件三模块打磨，阶段 3/4/5 作废）。*
