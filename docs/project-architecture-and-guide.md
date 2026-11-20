# Phantom / Nano 客户端项目架构与使用指南

本文档汇总了客户端的分层架构、多品牌与多 UI 隔离规范、原生资产组织机制、本地开发命令及自动化发布流程。

---

## 1. 项目概况

本项目是一套基于 **Flutter** 与 **Go/C 原生网络隧道内核 (sing-box)** 的高性能跨平台代理客户端，覆盖 **Android、iOS、macOS、Windows** 四大主流平台。

- **双品牌并行**：单一工程通过共享业务状态中台（`lib/state`）同时支持 **Phantom** 与 **Nano** 双发行版，并支持插拔多套完全独立的 UI 套系；
- **全原生隔离**：Android 独立 Flavor 包名与动态服务名；iOS/macOS 独立 Bundle ID 与多图标 Catalog；Windows 独立二进制名、PE 元数据与 `%APPDATA%` 数据目录；
- **零脏变更切换**：全平台原生配置采用无侵入式静态映射机制，切换品牌不产生大量二进制图片覆写。

---

## 2. 分层架构设计

系统严格遵循单向依赖原则：视图层订阅状态快照并触发 Commands，业务与控制器完全独立于 BuildContext 和路由：

```
+-------------------------------------------------------------------+
| 1. 应用装配入口 (lib/main.dart, lib/main_nano.dart, bootstrap.dart)|
+-------------------------------------------------------------------+
                                  │ 挂载根视图组件 / 驱动生命周期
                                  ▼
+-------------------------------------------------------------------+
| 2. UI 表现层 (lib/view/phantom/*, lib/view/nano/*, shared/*)      |
+-------------------------------------------------------------------+
                                  │ 订阅 StateSnapshot / 触发 Commands
                                  ▼
+-------------------------------------------------------------------+
| 3. 状态与业务编排层 (lib/state/*, Riverpod Providers)             |
+-------------------------------------------------------------------+
                                  │ 调用抽象接口
                                  ▼
+-------------------------------------------------------------------+
| 4. 服务与数据模型层 (lib/services/*, lib/models/*, i18n/*)         |
+-------------------------------------------------------------------+
                                  │ FFI / PlatformChannel / HTTP
                                  ▼
+-------------------------------------------------------------------+
| 5. 原生内核与平台驱动 (sing-box C-FFI, libcore.aar/dylib/dll)     |
+-------------------------------------------------------------------+
```

### 核心目录职责：
- **`lib/bootstrap.dart`**：全局初始化入口（单例防重入、窗口初态、系统托盘、品牌文案注入、异常兜底）；
- **`lib/view/`**：UI 表现层，套系物理隔离（`phantom/`、`nano/` 独立根视图与路由，`shared/` 通用组件库）；
- **`lib/state/`**：核心状态中台（鉴权、资产、连接代理、支付结账、客服工单），基于 Riverpod，与 UI 解耦；
- **`lib/config/`**：品牌配置中心（业务配置 `BrandConfig`、视觉外观 `BrandUiConfig`）；
- **`lib/core/`**：基础设施层（全局常量、加解密、统一异常 `AppException`、Design Tokens）；
- **`lib/models/`**：全局领域数据实体与 JSON 序列化模型；
- **`lib/services/`**：外部系统与原生服务（HTTP APIs、Singbox 原生 FFI、远程容灾下发等）；
- **`lib/localization/`**：多语言国际化管理（基于 Slang，生成物位于 `lib/gen/`）。

---

## 3. 多品牌与多 UI 架构

### ① 核心业务属性对照
两套品牌由 [`lib/config/brand_config.dart`](file:///Users/zheng/project/client/phantom/lib/config/brand_config.dart) 统一抽象：

| 属性 | Phantom (`PhantomBrandConfig`) | Nano (`NanoBrandConfig`) | 作用说明 |
| :--- | :--- | :--- | :--- |
| **应用名称 (`appName`)** | `Phantom` | `Nano` | 驱动窗口标题、托盘提示、关于页 |
| **本地混合端口 (`defaultListenPort`)** | `65533` | `65532` | 内核本地监听端口，两应用可并发共存 |
| **容灾配置链 (`serviceUrls`)** | Phantom 专属容灾服务集群 | Nano 专属容灾服务集群 | 启动时动态下发后端 API 与节点 |
| **备用容灾链 (`retryServiceUrls`)**| Phantom 备用容灾通道 | Nano 备用容灾通道 | 主节点不可用时的兜底容灾 |
| **官方 TG / 在线客服** | Phantom 官方社群与客服 | Nano 官方社群与客服 | “我的”与异常提示外链 |
| **HTTP User-Agent** | `Phantom` | `Phantom` (保持一致) | 严格与后端 WAF 安全白名单对齐 |

### ② Slang 多语言品牌文案动态覆盖
为了防止共享界面（登录页、条款说明、关于页等）写死特定品牌名，采用 **Slang 动态翻译覆盖机制**：
1. **词条链接**：所有包含品牌名的词条统一使用 `@:general.appTitle`（如 `"welcomeBackDesc": "使用您的 @:general.appTitle 账号登录"`）；
2. **全局注入**：在 App 启动入口 [`lib/bootstrap.dart`](file:///Users/zheng/project/client/phantom/lib/bootstrap.dart) 调用 `I18nManager().initialize(appName: brand.appName)`（内部触发 [`applyBrandOverrides`](file:///Users/zheng/project/client/phantom/lib/localization/i18n.dart)），直接在内存中将 `@:general.appTitle` 覆盖为当前激活品牌名，并级联刷新所有相关文案。

### ③ 多套独立 UI 插拔机制
遵循 **KISS 原则（零过度设计）**，采用“多入口 + 独立根组件 + 共享业务中台”：
- Phantom 入口 [`lib/main.dart`](file:///Users/zheng/project/client/phantom/lib/main.dart) 挂载 `PhantomApp()`；
- Nano 入口 [`lib/main_nano.dart`](file:///Users/zheng/project/client/phantom/lib/main_nano.dart) 挂载 `NanoApp()`；
- 两个 UI 套系拥有完全独立的页面、路由与视觉风格，业务中台 100% 复用。

---

## 4. 平台原生资产与隔离机制

### ① 资产目录组织
```
resources/icons/                 # 【构建期原始母图】不进运行时安装包，零包体冗余
├── nano/                       # icon.png (母图), adaptive-background.png, adaptive-foreground.png
└── phantom/                    # icon.png (母图)

assets/images/                   # 【运行时界面与托盘资产】受 Flutter Bundle 管理
├── nano/                       # app-logo.png / app-logo.ico / app-installer.ico / logo-t.png 等
└── phantom/                    # app-logo.png / app-logo.ico / app-installer.ico / logo-t.png 等

原生平台工程组织：
├── android/app/src/            # 官方标准同级源码集（src/main 公共基座，src/nano 与 src/phantom 专属 Flavor）
├── ios/
│   ├── Runner/Assets.xcassets/ # 同级收录 AppIcon-nano 与 AppIcon-phantom
│   └── brands/{brand}/         # Base.xcconfig（动态配置 ASSETCATALOG_COMPILER_APPICON_NAME）
├── macos/
│   ├── Runner/Assets.xcassets/ # 同级收录 AppIcon-nano 与 AppIcon-phantom
│   └── brands/{brand}/         # AppInfo.xcconfig（动态配置 ASSETCATALOG_COMPILER_APPICON_NAME）
└── windows/
    ├── brand.cmake             # 由 switch_brand / pack_windows 写入 BINARY_NAME
    ├── CMakeLists.txt          # 读取环境变量或 brand.cmake 确定可执行文件名
    └── runner/
        ├── CMakeLists.txt      # 根据 BINARY_NAME 自动注入 -DBRAND_NANO 宏
        ├── Runner.rc           # 条件编译宏动态绑定独立图标与公司/产品元数据
        └── resources/          # 同级收录 app_icon_nano.ico 与 app_icon_phantom.ico
```

### ② 各平台原生隔离实现
- **Android**：采用官方标准同级 Flavor。`src/phantom/res` 与 `src/nano/res` 独立存放启动图标与通知小图标，构建基于 `--flavor` 自动合并；`src/main/res` 仅保留公共主题样式与启动背景；
- **iOS & macOS**：采用官方原生 Asset Catalog 多图标方案。在 `Assets.xcassets` 中同级存放 `AppIcon-nano` 与 `AppIcon-phantom`，通过 xcconfig 中的 `ASSETCATALOG_COMPILER_APPICON_NAME` 动态绑定；
- **Windows**：同级存放 `app_icon_nano.ico` 与 `app_icon_phantom.ico`；`Runner.rc` 基于 `#if defined(BRAND_NANO)` 动态链接对应图标与公司/产品元数据（隔离 `%APPDATA%\Nano\Nano` 与 `%APPDATA%\Phantom\Phantom`）；
- **调度工具**：执行 `dart run tool/switch_brand.dart nano|phantom`，秒级同步轻量文本配置，全平台无任何图片覆写。

---

## 5. 本地开发与常用指令

所有日常操作均收敛至工程根目录的 `Makefile`：

```bash
# 1. 切换品牌原生配置并启动调试
make switch BRAND=nano && flutter run -t lib/main_nano.dart    # Nano
make switch BRAND=phantom && flutter run -t lib/main.dart      # Phantom

# 2. 图标生成（更换 resources/icons/{brand}/icon.png 母图后使用）
make icons-nano              # 重新生成 Nano 各端图标
make icons-phantom           # 重新生成 Phantom 各端图标
make icons                   # 一键重新生成双品牌全平台图标

# 3. 代码生成与静态校验
make gen                     # 执行 build_runner 自动生成模型
make translate               # 重新生成多语言代码 (dart run slang)
make test                    # 运行全量单元测试 (flutter test --no-pub)
make analyze                 # 执行静态代码分析 (flutter analyze lib/ test/ tool/)
```

---

## 6. 打包发布与 CI/CD

### ① 本地全平台打包指令
```bash
# Windows 安装包 (Inno Setup)
make build-windows BRAND=nano|phantom

# macOS DMG 镜像
make build-macos-dmg BRAND=nano|phantom

# Android 分 ABI 安装包 (APK)
make build-apk-split BRAND=nano|phantom

# iOS 归档打包
make switch BRAND=nano|phantom && make ios-release BRAND=nano|phantom
```

### ② GitHub Actions 自动化流水线
工作流独立配置于 [`.github/workflows/build-phantom.yml`](file:///Users/zheng/project/client/phantom/.github/workflows/build-phantom.yml) 与 [`.github/workflows/build-nano.yml`](file:///Users/zheng/project/client/phantom/.github/workflows/build-nano.yml)，两套品牌完全解耦并行：
1. **触发与发布机制**：
   - **日常 `git push` / `pull_request`（到 main 分支）**：仅快速执行 `check` 任务（代码生成与全量单元测试校验），不打包安装包，极致节省构建额度；
   - **网页端手动触发（`Run workflow`）**：
     - 若 `Release Tag` 留空：仅编译所选平台（Android / Windows / macOS）生成测试安装包（存储于 Artifacts）；
     - 若填写了 `Release Tag`（如 `nano-v1.0.12` 或 `phantom-v1.0.12`）：直接构建并将该品牌单独发布到 GitHub Releases；
   - **Git Tag 独立发布**：
     - 推送 `nano-v*`（如 `git tag nano-v1.0.11 && git push origin --tags`）：**仅触发 Nano 工作流并单独发布 Nano**；
     - 推送 `phantom-v*`（如 `git tag phantom-v1.0.11 && git push origin --tags`）：**仅触发 Phantom 工作流并单独发布 Phantom**；
     - 推送 `v*`（如 `git tag v1.0.11 && git push origin --tags`）：两套品牌同时触发并合并发布到同一 Release（兼容历史用法）；
2. **多端并行构建**：
   - **Android**：按 ABI 架构输出独立 APK（arm64-v8a、armeabi-v7a、x86_64），彻底去除臃肿的 universal 包；
   - **Windows**：编译对应架构二进制并输出独立 Inno Setup 安装包；
   - **macOS**：构建并封装对应品牌的独立 Universal DMG 镜像；

---

## 7. 核心开发守则

> [!IMPORTANT]
> **多语言生成规约**
> `lib/gen/translations*.g.dart` 为 slang 自动化生成代码，严禁手动修改。如需新增文案，请修改 `assets/translations/zh_CN.i18n.json` 或 `en.i18n.json` 并执行 `make translate`。

> [!WARNING]
> **HTTP User-Agent 严禁变更**
> 后端安全防护（WAF）针对 API 访问配置了严格的 UA 白名单。两款应用的 API 请求头必须维持统一的 `Phantom` 标识（定义于 `BrandConfig.httpUserAgent`），否则接口会被 WAF 拦截返回空数据。

> [!NOTE]
> **视图层禁止硬编码品牌信息**
> 所有页面需要展示应用名、Logo 或图标时，必须统一通过 `BrandConfig.appName` 或 `BrandUiConfig` 动态读取，确保多品牌与主题切换自动对齐。
