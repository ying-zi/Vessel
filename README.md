# Vessel

**纯客户端 iOS 容器管理工具**——通过 SSH / SFTP 直连服务器执行命令、管理 Docker 容器 / 数据库 / 文件；服务器端零安装，所有能力由 App 本地拼装命令远程执行。

> 项目已从早期的「对标 Web 面板」收敛为聚焦的容器管理工具：只保留**容器 / 数据库 / 文件**三个模块 + 设置底座，不再以替代面板为目标。

- 语言：Swift / SwiftUI，iOS 26 Liquid Glass 设计语言
- 最低部署：iOS 26.0
- 依赖：Swift Package Manager（swift-nio-ssh、swift-crypto、SwiftTerm）
- Bundle ID：`com.lone.vessel`
- 本地化：中英双语，String Catalog + 内置中文包

## 模块

| 模块 | 能力 |
|---|---|
| **容器** | 容器列表 / 详情 / 日志 / 创建 / 重建、镜像、网络、存储卷、Compose 编排（纯 YAML + 单 service 图形化编辑，真相来源是 yml）、远程模板仓库 |
| **数据库** | MySQL / PostgreSQL / Redis 连接管理、库表浏览、SQL 查询执行（历史 / TSV·CSV 导出 / 耗时行数统计）、实例状态 / 进程 / 慢查询降级、Web 管理界面跳转 |
| **文件** | 类系统「文件」App 的导航与多选、SFTP 优先 + SSH 回退的增删改移动、在线/文本编辑、批量传输进度、获取信息、压缩解压、本地 LRU 缓存 |
| **设置** | 服务器管理（添加 / 编辑 / 测试连接 / 凭证存钥匙串）、内置 SSH 悬浮终端、语言、缓存、模块开关 |

底座：`Core/` 提供 SSH 会话与共享连接、PTY 终端、SFTP v3、Keychain、LRU 缓存、本地化等根级能力；`App/` 用 `TabRegistry` 注册表动态装配各模块 Tab。

## 目录结构

根目录平铺 `Core` 与四个功能模块，无 `Modules` 中间层；每层遵循「一个 Core + 若干平级模块」，Core 只放两个以上模块共用的东西。

```
Vessel/
├── App/                      VesselApp.swift(@main)、TabRegistry.swift、ContentView.swift
├── Core/                     Navigation / Theme / Session / SSH / SFTP / Cache / Keychain / Localization
├── Docker/                   Tab/View + Core / Containers / Images / Networks / Compose
├── Database/                 Tab/View + Core / MySQL / PostgreSQL / Redis
├── Files/                    Tab/View + Core / Browser / Detail / Editor
├── Settings/                 Tab/View + Core / Servers / Terminal / Language / Cache
├── Resources/Assets.xcassets/ AccentColor + AppIcon
└── Localizable.xcstrings     中英双语 String Catalog
```

**依赖方向**：功能模块 → 本层 Core → 根 Core；平级模块互不依赖；根 Core 不依赖任何模块。App 层是唯一组装者。删除任意模块目录 + 删 `TabRegistry.modules` 对应行，项目仍可编译。

## 本地运行

需要 Xcode 26（含 iOS 26 SDK）。首次打开会自动解析 SPM 依赖。

```bash
open Vessel.xcodeproj
# 选择 iOS 26 模拟器，Cmd+R 运行
```

## CI / 构建

推送 tag 触发 `.github/workflows/build.yml`，在 `macos-26`（Xcode 26）上构建未签名 IPA 并发布到 Release。

| tag 前缀 | 示例 | 构建类型 | Release 标记 |
|---|---|---|---|
| `t` | `t1.107.0` | 测试构建 | pre-release |
| `v` | `v1.0.0` | 正式构建 | 正式版本 |

产物命名：`Vessel-<版本>-<构建时间UTC>-<channel>-unsigned.ipa`。未签名 IPA 可通过 AltStore / SideStore 侧载安装。

## 文档

- `AI_README.md`：面向 AI / 接手开发者的架构、铁律与发版手册
- `docs/`：代码审查与规划、任务进度追踪、后续任务前瞻规划
