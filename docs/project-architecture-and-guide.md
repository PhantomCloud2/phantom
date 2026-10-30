# Phantom / Nano 客户端项目架构与使用说明文档

本文档全面梳理了客户端的整体架构设计、多品牌隔离规范、资产组织机制、本地运行命令以及打包发布流程。

---

## 目录
1. [项目概况](#1-项目概况)
2. [分层架构设计](#2-分层架构设计)
3. [多品牌与多 UI 架构](#3-多品牌与多-ui-架构)
4. [平台原生资产与隔离机制](#4-平台原生资产与隔离机制)
5. [本地开发与调试指南](#5-本地开发与调试指南)
6. [打包与发布指南](#6-打包与发布指南)
7. [GitHub Actions 自动化流水线](#7-github-actions-自动化流水线)
8. [开发注意事项与核心规约](#8-开发注意事项与核心规约)

---

## 1. 项目概况

本项目是一套基于 **Flutter** 与 **Go/C 原生网络隧道内核 (sing-box)** 的高性能跨平台代理客户端，覆盖 **macOS、Windows、Android、iOS** 四大主流平台。

- **单工程支持双品牌与多套独立 UI 并行**：一套纯净的核心业务状态中台（`lib/state`）同时支持 **Phantom** 与 **Nano** 两个品牌发行版，并支持极简插拔多套完全不同的 UI 结构（形态 B）。
- **全平台原生完全隔离**：Windows 二进制名、安装目录及 `%APPDATA%` 数据目录彻底解耦；macOS 与 iOS 独立 Bundle ID 与显示名称；Android 基于 Flavor 隔离包名与动态服务名，支持两款应用在同机并发共存。
- **纯净原生接入与 KISS 原则**：全平台采用零侵入式的静态资源与原生配置切换机制，无任何修改 macOS Dock 栏等系统级 Swift/MethodChannel 危险操作，拒绝过度设计。

---

## 2. 分层架构设计

系统遵循单向依赖原则：视图层只订阅状态不可逆向依赖具体实现；业务逻辑与控制器完全独立于 BuildContext 和路由：

```
+-------------------------------------------------------------------+
|                           应用启动装配入口                        |
|   (lib/main.dart, lib/main_nano.dart, lib/bootstrap.dart)         |
+-------------------------------------------------------------------+
                                  │ 挂载对应品牌的根视图组件 / 驱动生命周期
                                  ▼
+-------------------------------------------------------------------+
|                           UI 表现与视图外壳                       |
|   (lib/view/phantom/*, lib/view/nano/*, lib/view/shared/*)        |
+-------------------------------------------------------------------+
                                  │ 订阅 StateSnapshot / 触发 Commands
                                  ▼
+-------------------------------------------------------------------+
|                        状态管理与业务编排层                       |
|   (lib/state/*, Riverpod Providers, StateControllers)             |
+-------------------------------------------------------------------+
                                  │ 调用抽象接口
                                  ▼
+-------------------------------------------------------------------+
|                        基础服务与领域模型层                       |
|   (lib/services/*, lib/models/*, lib/localization/*, lib/core/*)  |
+-------------------------------------------------------------------+
                                  │ FFI / PlatformChannel / HTTP
                                  ▼
+-------------------------------------------------------------------+
|                     原生底层适配与核心内核                        |
|   (libcore.dylib/dll, singbox native, SharedPreferences, Dio)     |
+-------------------------------------------------------------------+
```

### 核心分层模块职责：
- **`lib/bootstrap.dart`**：全局生命周期初始化、单例防重入、窗口初态配置、系统托盘、全局异常兜底与 ProviderScope 装配。
- **`lib/view/`**：纯 UI 表现层，按品牌套系物理独立隔离：
  - `phantom/`：Phantom 专属套系（根视图 `app.dart`、路由 `routes.dart`、布局骨架 `layout/`、业务页面 `pages/`、工具 `utils/`）；
  - `nano/`：Nano 专属套系（独立根视图 `app.dart`、专属路由表 `routes.dart`、预留独立页面 `pages/`）；
  - `shared/`：跨 UI 纯展示积木库（通用组件 `widgets/`、弹窗 `dialogs/` 与数据格式化器 `presentation/`）。
- **`lib/state/`**：核心业务状态中台（Session 鉴权、Account 资产、Connection 代理隧道、Commerce 支付结账、Support 客服等），基于 Riverpod，与 UI 100% 解耦。
- **`lib/config/`**：品牌配置中心。分为纯业务数据抽象 `BrandConfig` 与视觉外观抽象 `BrandUiConfig`。
- **`lib/models/`**：全局领域数据实体与 JSON 序列化模型（User, Order, Plan, Ticket 等）。
- **`lib/services/`**：统一外部基础设施与系统平台服务（HTTP APIs、Singbox 原生代理 FFI、系统托盘 Tray、远程容灾配置等）。
- **`lib/localization/`**：多语言国际化管理（`i18n.dart` 与 `translations.g.dart`）。
- **`lib/core/`**：底层工具、异常规约（`errors/`）、设计令牌（`theme/`）与静态常量（`constants.dart`）。

---

## 3. 多品牌与多 UI 架构

### 品牌配置对照：
```
lib/config/
├── brand_config.dart       # 品牌业务配置（名称、默认端口、远端配置下发地址、客服与TG外链等）
└── brand_ui_config.dart    # 品牌视觉配置（窗口启动/最小尺寸、Logo 路径、托盘图标路径等）
```

| 属性 | Phantom 品牌 (`PhantomBrandConfig`) | Nano 品牌 (`NanoBrandConfig`) | 说明 |
| :--- | :--- | :--- | :--- |
| **应用名称 (`appName`)** | `Phantom` | `Nano` | 驱动窗口标题、托盘提示、设置关于页 |
| **默认监听端口 (`defaultListenPort`)** | `65533` | `65532` | 内核本地监听混合端口（两品牌端口独立） |
| **服务配置地址 (`serviceUrls`)** | 8.217.204.148 等四组容灾地址 | 47.76.194.59 等四组容灾地址 | 启动时动态下发后端 API 与节点 |
| **备用分享链 (`retryServiceUrls`)** | Phantom 专属腾讯文档分享链 | Nano 专属腾讯文档分享链 | 主节点宕机时的备用容灾通道 |
| **默认在线客服 (`defaultChatUrl`)** | `https://8.217.204.148/api/chat.html` | `http://47.86.33.31/chat/` | 启动异常时的“联系客服”外链 |
| **官方 TG 频道 (`telegramChannelUrl`)** | `https://t.me/+4lJv0rPdfJVjNzQ1` | `https://t.me/+KkJpoRlvXbgzZDc1` | “我的”页面与“更多”页面社群链接 |
| **HTTP 请求头 (`httpUserAgent`)** | `Phantom` | `Phantom` (防 WAF 统一白名单) | 严格与后端 WAF 安全校验对齐 |

### 多套独立 UI 架构（形态 B - 极简接入规范）：
为了支持不同品牌呈现完全不同的页面交互（例如 Phantom 是经典的四标签侧边栏结构，而 Nano 可以是紧凑的单页浮窗结构），项目遵循 **KISS 原则（零过度设计）**，采用“多入口 + 独立根组件 + 共享业务中台”机制：
1. **共享核心底座**：所有隧道连接、节点测速、登录认证、订单支付均由 `lib/state/` 统一管理，业务层 100% 复用。
2. **插拔式 Root AppShell**：
   - Phantom 在 [`lib/main.dart`](file:///Users/zheng/project/client/phantom/lib/main.dart) 中挂载 `appBuilder: (_) => const PhantomApp()`；
   - Nano 在 [`lib/main_nano.dart`](file:///Users/zheng/project/client/phantom/lib/main_nano.dart) 中挂载 `appBuilder: (_) => const NanoApp()`（过渡期共用 `PhantomApp()`）；
   - 两个 UI 拥有完全自主的路由与布局逻辑，互不侵入，编译期清晰隔离。

---

## 4. 平台原生资产与隔离机制

### ① 资产目录与原生配置组织
所有品牌资产在源码中完全对称收敛：
```
assets/images/
├── nano/       # 蜂巢黄蓝 Logo、app-logo.ico、app-installer.ico、logo-t.png
└── phantom/    # 幽灵蓝紫 Logo、app-logo.ico、app-installer.ico、logo-t.png

原生平台品牌资产库：
├── macos/brands/{brand}/      # AppInfo.xcconfig (名称与 Bundle ID) + AppIcon.appiconset
├── windows/brands/{brand}/    # Runner.rc (公司名与产品名，隔离 %APPDATA% 数据目录)
├── android/brands/{brand}/    # res/ (mipmap 各分辨率启动图标与通知小图标)
└── ios/brands/{brand}/        # Base.xcconfig (Bundle ID 与显示名) + AppIcon.appiconset
```

### ② 各平台原生隔离实现
- **Windows**：
  - `windows/CMakeLists.txt` 根据 `$ENV{BRAND}` 或 `windows/brand.cmake` 动态编译输出 `nano.exe` 或 `phantom.exe`；
  - `windows/brands/{brand}/Runner.rc` 将 `CompanyName` 与 `ProductName` 分别定义为 `Nano` 或 `Phantom`，驱动 `path_provider_windows` 将数据和配置隔离存放在 `%APPDATA%\Nano\Nano` 与 `%APPDATA%\Phantom\Phantom`；
  - `make_exe.iss` 安装包脚本在卸载时动态清理 `{userappdata}\{#AppName}` 并向下兼容历史老目录。
- **macOS**：
  - `macos/brands/{brand}/AppInfo.xcconfig` 动态定义 `PRODUCT_NAME`（Nano/Phantom）与 `PRODUCT_BUNDLE_IDENTIFIER`（`com.nanocloud` / `com.phantom`），支持两款 App 同时共存于 `/Applications`。
- **Android**：
  - `android/app/build.gradle` 声明 `flavorDimensions "brand"`，输出独立 `applicationId`；
  - `ServiceNotification.kt` 常驻通知标题、渠道名及 `VPNService.kt` 系统 VPN 会话名消除写死，动态读取 `R.string.app_name`。
- **iOS**：
  - `ios/brands/{brand}/Base.xcconfig` 动态定义 `BASE_BUNDLE_IDENTIFIER` 与 `APP_DISPLAY_NAME`，`Info.plist` 与 App Group 动态绑定。

### ③ 一键调度工具
执行 `dart run tool/switch_brand.dart nano` 或 `phantom`，秒级将对应品牌的文件分发到各原生工程的目标目录。

---

## 5. 本地开发与调试指南

### ① 一键切换与运行
```bash
# 切换为 Nano 原生配置与图标并启动
make switch BRAND=nano       # 或: dart run tool/switch_brand.dart nano
flutter run -t lib/main_nano.dart

# 切换为 Phantom 原生配置与图标并启动
make switch BRAND=phantom    # 或: dart run tool/switch_brand.dart phantom
flutter run -t lib/main.dart
```
> [!TIP]
> 切换品牌后若本地原生编译缓存未更新，执行一次 `flutter clean` 即可强制重编原生资源。

### ② 图标重编与自动化测试
```bash
# 更换 assets/images/{brand}/app-logo.png 后，重新生成全平台多分辨率图标
make icons-nano              # 重新生成 Nano 全平台图标
make icons-phantom           # 重新生成 Phantom 全平台图标

# 执行单元测试与静态分析
make test                    # 或: flutter test --no-pub
flutter analyze --no-pub lib/ test/ tool/
```

---

## 6. 打包与发布指南

项目推荐使用统一的 `Makefile` 指令驱动多平台打包（底层自动衔接 `tool/pack_windows.dart`、`flutter build` 与打包工具）：

### ① Windows 安装包打包（Inno Setup）
```bash
# 构建 Nano 安装包（生成 nano.exe 与 nano_win_amd64_setup.exe）
make build-windows BRAND=nano

# 构建 Phantom 安装包（生成 phantom.exe 与 phantom_win_amd64_setup.exe）
make build-windows BRAND=phantom
```
*(底层等价命令：`dart run tool/pack_windows.dart --brand=nano|phantom`)*

### ② macOS DMG 镜像打包
```bash
# 构建 Nano DMG（生成 Nano.app 并封装进 Nano-macOS-universal.dmg）
make build-macos-dmg BRAND=nano

# 构建 Phantom DMG（生成 Phantom.app 并封装进 Phantom-macOS-universal.dmg）
make build-macos-dmg BRAND=phantom
```

### ③ Android 安装包打包
```bash
# 构建 Universal APK（或使用 build-apk-split 分包 / build-aab 谷歌商店包）
make build-apk BRAND=nano     # 构建 Nano APK
make build-apk BRAND=phantom  # 构建 Phantom APK
```

### ④ iOS 应用打包
```bash
make switch BRAND=phantom
flutter build ipa --release -t lib/main.dart
```

---

## 7. GitHub Actions 自动化流水线

工程配置了完整的 CI/CD 工作流 [`.github/workflows/build.yml`](file:///Users/zheng/project/client/phantom/.github/workflows/build.yml)。

每次推送 Tag（如 `v1.0.10`）或在 Actions 中手动触发构建时，流水线会自动执行：
1. **Pre-flight Check (`check` job)**：在 Ubuntu 镜像中运行代码生成、静态分析与单元测试（`flutter test --no-pub`），拦截基础质量问题。
2. **Android CI**：通过 Gradle Flavor 并行输出 Phantom 与 Nano 的 Universal / 分架构 APK（`*phantom*.apk` 与 `*nano*.apk`）。
3. **Windows CI**：先构建输出 `phantom.exe` 并打包 `phantom_win_amd64_setup.exe`；随后自动切换 Nano，编译 `nano.exe` 并生成带有 Nano 独立数据目录和图标的 `nano_win_amd64_setup.exe`。
4. **macOS CI**：先构建 `Phantom.app` 封装 `Phantom-macOS-universal.dmg`；随后自动切换 Nano 构建 `Nano.app` 封装 `Nano-macOS-universal.dmg`。
5. **GitHub Releases**：自动汇总并分发所有平台的安装包产物到 Release 页面。

---

## 8. 开发注意事项与核心规约

> [!IMPORTANT]
> **多语言代码生成规约**
> `lib/gen/translations*.g.dart` 为 slang 自动化生成代码，**严禁手动直接修改**。如需新增或更改文案，请修改 `assets/translations/zh_CN.i18n.json` 或 `en.i18n.json`，并在根目录下执行命令重新生成：
> ```bash
> dart run slang
> ```

> [!WARNING]
> **HTTP User-Agent 不可随意更改为 Nano**
> 后端安全防护（WAF）针对 API 访问有严格的 UA 白名单规则。所有 API 请求头必须维持统一的 `Phantom` 标识（定义在 `BrandConfig.httpUserAgent`），不得将网络请求头的 UA 字段更改为 Nano，否则可能导致接口返回 0 字节并触发解析异常。

> [!NOTE]
> **视图层不硬编码品牌名称与图标路径**
> 所有页面（登录、注册、设置、关于弹窗等）如果需要获取当前应用名或图标，必须通过 `BrandConfig.appName`、`BrandUiConfig.logoTitle` 或 `BrandUiConfig.appLogo` 动态获取，确保后续拓展新品牌或切换品牌时 100% 自动对齐。
