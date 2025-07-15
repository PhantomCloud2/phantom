# 自定义标题栏实现说明

本项目已成功实现了Windows和Mac系统的自定义Material Design标题栏，替代了系统自带的标题栏。

## 实现的功能

### ✅ 已完成的功能
1. **跨平台支持**：支持Windows、Mac和Linux桌面平台
2. **Material Design风格**：采用Material Design 3设计规范
3. **自定义窗口控制按钮**：最小化、最大化/还原、关闭按钮
4. **响应式设计**：根据主题自动调整颜色
5. **拖拽功能**：支持拖拽窗口移动
6. **无缝集成**：与现有应用布局完美融合

### 🎨 设计特点
- 遵循Material Design 3设计规范
- 支持明暗主题自动切换
- 窗口控制按钮具有悬停和点击效果
- 标题居中显示，支持自定义
- 阴影效果增强视觉层次

## 技术实现

### 依赖包
```yaml
dependencies:
  window_manager: ^0.3.9  # 窗口管理
  bitsdojo_window: ^0.1.6  # 自定义窗口控制
```

### 核心文件修改

#### 1. 主入口文件 (`lib/main.dart`)
- 添加了窗口管理器初始化
- 配置窗口选项（大小、最小尺寸、标题栏样式）
- 设置bitsdojo_window配置

#### 2. 应用配置 (`lib/app.dart`)
- 在MaterialApp.router的builder中添加自定义标题栏
- 仅在桌面平台显示自定义标题栏
- 移动平台继续使用系统标题栏

#### 3. 自定义标题栏组件 (`lib/view/widget/custom_title_bar.dart`)
- 实现Material Design风格的标题栏
- 包含窗口控制按钮（最小化、最大化、关闭）
- 支持拖拽移动窗口
- 响应式主题支持

#### 4. Windows平台配置 (`windows/runner/win32_window.cpp`)
- 移除系统标题栏：`WS_OVERLAPPEDWINDOW & ~WS_CAPTION`
- 保留窗口边框和调整大小功能

#### 5. Mac平台配置 (`macos/Runner/MainFlutterWindow.swift`)
- 设置窗口样式：`fullSizeContentView`
- 隐藏系统标题：`titleVisibility = .hidden`
- 透明标题栏：`titlebarAppearsTransparent = true`

## 使用方法

### 基本使用
```dart
CustomTitleBar(
  title: 'Phantom',
  centerTitle: true,
)
```

### 高级配置
```dart
CustomTitleBar(
  title: '自定义标题',
  backgroundColor: Colors.blue,
  foregroundColor: Colors.white,
  centerTitle: false,
  height: 60.0,
  leading: IconButton(
    icon: Icon(Icons.menu),
    onPressed: () {},
  ),
  actions: [
    IconButton(
      icon: Icon(Icons.settings),
      onPressed: () {},
    ),
  ],
)
```

## 平台兼容性

| 平台 | 支持状态 | 说明 |
|------|----------|------|
| Windows | ✅ 完全支持 | 自定义标题栏 + 窗口控制 |
| macOS | ✅ 完全支持 | 自定义标题栏 + 系统窗口控制 |
| Linux | ✅ 理论支持 | 需要测试验证 |
| Android | ✅ 系统标题栏 | 使用AppBar |
| iOS | ✅ 系统标题栏 | 使用AppBar |
| Web | ✅ 系统标题栏 | 使用AppBar |

## 注意事项

1. **依赖版本**：确保使用兼容的依赖版本
2. **平台检测**：代码会自动检测平台，桌面平台使用自定义标题栏
3. **窗口大小**：默认窗口大小为1200x800，最小尺寸为780x560
4. **主题适配**：标题栏会自动适配应用主题

## 故障排除

### 常见问题

1. **编译错误**
   ```bash
   flutter clean
   flutter pub get
   flutter run -d windows
   ```

2. **窗口控制按钮不显示**
   - 检查是否在桌面平台运行
   - 确认bitsdojo_window依赖正确安装

3. **标题栏样式异常**
   - 检查主题配置
   - 确认Material Design 3启用

## 开发建议

1. **测试多平台**：在不同操作系统上测试效果
2. **主题一致性**：确保标题栏与应用主题保持一致
3. **用户体验**：考虑添加更多自定义选项
4. **性能优化**：监控窗口操作的性能影响

## 未来改进

- [ ] 添加更多窗口控制选项
- [ ] 支持自定义窗口控制按钮样式
- [ ] 添加窗口状态管理
- [ ] 优化不同DPI下的显示效果
- [ ] 添加动画效果