# Phantom / Nano 客户端项目架构与使用指南

本文档汇总客户端的分层架构、多品牌与多 UI 隔离规范、原生资产组织、本地开发命令及发布流程。具体数值（端口、URL、版本号）以代码和配置文件为准，文档不重复记录。

---

## 1. 项目概况

基于 **Flutter** 与 **sing-box 原生内核** 的跨平台代理客户端，覆盖 **Android、iOS、macOS、Windows**。

- **双品牌并行**：单一工程通过共享状态中台（`lib/state`）同时支持 **Phantom** 与 **Nano**，各品牌拥有完全独立的 UI 套系；
- **全原生隔离**：Android 独立 Flavor 包名；iOS/macOS 独立 Bundle ID 与图标；Windows 独立二进制名与 `%APPDATA%` 数据目录；
- **零脏变更切换**：切换品牌只同步轻量文本配置，不覆写二进制图片。

> 版本基线以配置文件为准：Flutter/Dart 见 `pubspec.yaml` 与 CI 的 `FLUTTER_VERSION`；Android 工具链见 `android/settings.gradle`、`android/app/build.gradle`；内核版本由 `CORE_VERSION` / `core_version` 指定（默认取 `phantom-core` 最新 Release）。iOS 使用 Swift Package Manager（无 CocoaPods）。

---

## 2. 分层架构

单向依赖：视图层订阅状态并触发 Commands，业务逻辑独立于 BuildContext 和路由。

```
应用装配入口 (lib/main.dart, lib/main_nano.dart, lib/bootstrap.dart)
        ▼
UI 表现层 (lib/view/phantom/*, lib/view/nano/*, lib/view/shared/*)
        ▼  订阅状态 / 触发 Commands
状态与业务编排层 (lib/state/*, Riverpod)
        ▼
服务与数据模型层 (lib/services/*, lib/models/*, lib/localization/*)
        ▼  FFI / PlatformChannel / HTTP
原生内核与平台驱动 (sing-box: libcore.aar / dylib / dll)
```

核心目录：
- `lib/bootstrap.dart`：全局初始化（单例防重入、窗口、托盘、品牌文案注入、异常兜底）；
- `lib/view/`：`phantom/`、`nano/` 各有独立根视图与路由，`shared/` 为通用组件；
- `lib/state/`：鉴权、资产、连接代理、支付、工单等状态，与 UI 解耦；
- `lib/config/`：品牌配置（`BrandConfig` 业务配置、`BrandUiConfig` 视觉配置）；
- `lib/core/`：常量、加解密、统一异常 `AppException`、Design Tokens；
- `lib/models/`、`lib/services/`：数据实体；HTTP API、sing-box FFI、容灾下发；
- `lib/localization/`：基于 Slang 的多语言，生成物位于 `lib/gen/`。

---

## 3. 多品牌与多 UI

- **品牌配置**：[`lib/config/brand_config.dart`](../lib/config/brand_config.dart) 通过 `AppBrandConfig` 抽象应用名、本地端口（两品牌端口不同，可并发运行）、容灾链、客服与社群链接等；视觉配置见 [`brand_ui_config.dart`](../lib/config/brand_ui_config.dart)。
- **多入口 + 独立根组件**：[`lib/main.dart`](../lib/main.dart) 挂载 `PhantomApp()`，[`lib/main_nano.dart`](../lib/main_nano.dart) 挂载 `NanoApp()`，业务中台 100% 复用。
- **品牌文案动态覆盖**：含品牌名的词条统一写 `@:general.appTitle`；启动时 [`bootstrap.dart`](../lib/bootstrap.dart) 调用 `I18nManager().initialize(appName: brand.appName)`，由 [`applyBrandOverrides`](../lib/localization/i18n.dart) 在内存中覆盖该词条并级联刷新。

---

## 4. 平台原生资产与隔离

```
resources/icons/{brand}/     # 构建期母图（icon.png 等），不进安装包
assets/images/{brand}/       # 运行时界面与托盘资产（app-logo、logo-t 等）
android/app/src/{main,nano,phantom}/   # 标准 Flavor 源码集
ios|macos/…/Assets.xcassets/ # AppIcon-nano 与 AppIcon-phantom 并存
ios/brands/{brand}/Base.xcconfig、macos/brands/{brand}/AppInfo.xcconfig
windows/brand.cmake + runner/Runner.rc + resources/app_icon_{brand}.ico
```

- **Android**：`--flavor` 自动合并 `src/{brand}`，`src/main` 仅放公共资源；
- **iOS / macOS**：xcconfig 中 `ASSETCATALOG_COMPILER_APPICON_NAME` 绑定对应图标；
- **Windows**：`brand.cmake` 决定 `BINARY_NAME`，`Runner.rc` 按 `BRAND_NANO` 宏选择图标与元数据，数据目录为 `%APPDATA%\{Brand}\{Brand}`；
- **切换工具**：`dart run tool/switch_brand.dart nano|phantom`；
- **平台差异**：macOS 默认使用 `mixed` 代理模式；选择「虚拟网卡（`tun`）」模式时，在连接阶段通过内嵌的 LaunchDaemon 特权 Helper (`tunnel-helper`) 启用 TUN，无需以管理员身份重启整个 GUI 应用。

---

## 5. 本地开发

日常操作统一走根目录 `Makefile`（`make help` 查看全部）：

```bash
make prepare                       # 依赖 + 代码生成 + 多语言（= get gen translate）
make macos-prepare                 # 下载预编译内核并准备工程（另有 windows-/android-/ios-/linux-prepare）
make macos-prepare CORE_VERSION=v1.14.4   # 指定内核版本，默认 latest

make run BRAND=nano|phantom        # 切换品牌并运行（默认 phantom）
make icons                         # 更换母图后重新生成双品牌图标（icons-nano / icons-phantom）
make gen / make translate          # build_runner / slang 代码生成
make test / make analyze           # 单元测试 / 静态分析
```

---

## 6. 打包发布与 CI/CD

本地打包：

```bash
make build-windows BRAND=nano|phantom        # Windows 安装包 (Inno Setup)
make build-macos-dmg BRAND=nano|phantom      # macOS DMG
make build-apk-split BRAND=nano|phantom      # Android 分 ABI APK
make switch BRAND=… && make ios-release BRAND=…   # iOS 归档
```

GitHub Actions：[`build-phantom.yml`](../.github/workflows/build-phantom.yml) 与 [`build-nano.yml`](../.github/workflows/build-nano.yml) 相互独立。

| 触发方式 | 行为 |
| :--- | :--- |
| push / PR 到 main | 仅跑 `check`（代码生成 + 全量测试），不打包；只改 `docs/**`、`**.md`、`.gitignore` 不触发 |
| 手动 `Run workflow` | 按勾选平台打包；`Release Tag` 为空只产出 Artifacts，填写则发布到 Release；`core_version` 指定内核版本 |
| tag `nano-v*` / `phantom-v*` | 仅构建并发布对应品牌 |
| tag `v*` | 两个品牌同时构建并合并发布 |

发布构建均开启 `--obfuscate --split-debug-info`；Android 按 ABI 输出独立 APK（无 universal 包），Windows 输出 Inno Setup 安装包，macOS 输出 Universal DMG。

---

## 7. 核心开发守则

> [!IMPORTANT]
> **多语言生成规约**
> `lib/gen/translations*.g.dart` 为 slang 生成代码，严禁手改。新增文案请修改 `assets/translations/zh_CN.i18n.json` / `en.i18n.json` 后执行 `make translate`。

> [!WARNING]
> **HTTP User-Agent 严禁变更**
> 后端 WAF 对 UA 配置了白名单，两款应用的 API 请求头必须统一为 `Phantom`（`BrandConfig.httpUserAgent`），否则接口会被拦截并返回空数据。

> [!NOTE]
> **视图层禁止硬编码品牌信息**
> 应用名、Logo、图标必须通过 `BrandConfig.appName` 或 `BrandUiConfig` 动态读取。
