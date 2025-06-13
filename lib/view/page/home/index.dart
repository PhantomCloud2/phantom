import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/view/page/home/widget/stat.dart';
import 'package:phantom/view/page/my/invite/index.dart';
// import 'package:phantom/view/auth/login.dart';
import 'package:provider/provider.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/view/page/home/widget/subscribe.dart';
import 'dart:io';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> with TickerProviderStateMixin {
  var isConnect = false;
  bool _hasFetchedStat = false;
  final double connectIconSize = 86.0;

  String? currentVersion = '';
  String? newVersion = '';
  String? downloadUrl = '';

  bool hasUpdate = false;

  bool isStared = false;
  bool isLoading = false;

  // 添加动画控制器
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late AnimationController _scaleController;
  late AnimationController _rippleController;

  late Animation<double> _pulseAnimation;
  late Animation<double> _rotationAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rippleAnimation;

  @override
  void initState() {
    super.initState();

    // 初始化动画控制器
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );

    _rotationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _rippleController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    // 初始化动画
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.1,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _rotationAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _rotationController,
      curve: Curves.elasticOut,
    ));

    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: Curves.easeInOut,
    ));

    _rippleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _rippleController,
      curve: Curves.easeOut,
    ));

    // 启动脉冲动画
    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _rotationController.dispose();
    _scaleController.dispose();
    _rippleController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasFetchedStat) {
      // 在页面切换时只调用一次
      final store = Provider.of<GlobalStore>(
        context,
      );
      if (store.backendUrl.isEmpty) return;
      if (!store.isLogin) return;
      store.fetchStat();
      store.fetchSubscription();
      checkForUpdates();
      _hasFetchedStat = true; // 设置标志位为 true
    }
  }

  void checkForUpdates() async {
    final store = Provider.of<GlobalStore>(context, listen: false);
    if (store.v == null) await store.fetchVersion();
    final cur = await PackageInfo.fromPlatform();
    currentVersion = cur.version;

    // 判断当前系统
    if (Platform.isWindows) {
      newVersion = store.v?.windowsVersion;
      downloadUrl = store.v?.windowsDownloadUrl;
    } else if (Platform.isMacOS) {
      newVersion = store.v?.macosVersion;
      downloadUrl = store.v?.macosDownloadUrl;
    } else if (Platform.isAndroid) {
      newVersion = store.v?.androidVersion;
      downloadUrl = store.v?.androidDownloadUrl;
    }

    // 如果下载链接为null或当前系统不在这三个之中，则忽略
    if (downloadUrl == null) return;

    // 比较版本
    if (newVersion != null && newVersion != cur.version) {
      // 使用 addPostFrameCallback 确保在构建完成后显示弹窗
      // WidgetsBinding.instance.addPostFrameCallback((_) {
      //   _showUpdateDialog(
      //       currentVersion ?? '', newVersion ?? '', downloadUrl ?? '');
      // });
      setState(() {
        hasUpdate = true;
      });
    }
  }

  void _showUpdateDialog(String curV, String newV, String downloadUrl) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('版本更新'),
          content: Text('有新版本可用。当前版本：$curV，最新版本：$newV 。点击按钮即可下载。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () {
                // 跳转到下载链接
                launchUrl(Uri.parse(downloadUrl),
                    mode: LaunchMode.externalApplication);
                Navigator.of(context).pop();
              },
              child: const Text('下载'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    SingboxState sb = Provider.of<SingboxState>(context);
    final goRouter = GoRouter.of(context);
    final store = Provider.of<GlobalStore>(context);
    final sub = store.sub;
    final flowData = store.flowData;

    setState(() {
      isLoading = (sb.status == const SingboxStatus.starting() ||
              sb.status == const SingboxStatus.stopping()) ||
          sb.cd;
      sb.cd = false;
      isStared = sb.status == const SingboxStatus.started();
    });
    // final isLoading = sb.status == const SingboxStatus.starting() ||
    //     sb.status == const SingboxStatus.stopping();
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 0.0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center, // 垂直居中
          crossAxisAlignment: CrossAxisAlignment.center, // 水平居中
          children: [
            // Text('${sb.status}'),
            if (hasUpdate)
              FilledButton.icon(
                onPressed: () => _showUpdateDialog(
                    currentVersion ?? '', newVersion ?? '', downloadUrl ?? ''),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('发现新版本！'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.orange,
                ),
              ),
            if (store.isLogin) ...[
              if (store.stat.isNotEmpty) ...[
                const Stat(),
              ],
              const Spacer(),
              _buildToggleButton(context),
              // 弹窗方式
              // ElevatedButton(
              //     onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              //         builder: (BuildContext context) => const LoginPage())),
              //     child: const Text('登录')),
              const SizedBox(height: 15),
              Text(
                sb.status == const SingboxStatus.started()
                    ? '已连接'
                    : isLoading
                        ? '连接中'
                        : '未连接',
                style: TextStyle(
                    color: sb.status == const SingboxStatus.started()
                        ? theme.colorScheme.primary
                        : theme.colorScheme.secondary),
              ),
              const Spacer(),

              // 流量统计信息
              // sb.status == const SingboxStatus.started()
              //     ? sb.buildStatsInfo(context)
              //     : const SizedBox(),

              if (sub != null) ...[
                IntrinsicHeight(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 节点选择
                      Expanded(
                        child: sb.status == const SingboxStatus.started()
                            ? sb.buildGroupsList(theme)
                            : Card(
                                elevation: 0.0,
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '节点选择',
                                        style: TextStyle(
                                          fontSize: theme
                                              .textTheme.titleMedium?.fontSize,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 10.0),
                                      const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.start,
                                        children: [
                                          Text(
                                            '未启动',
                                            style: TextStyle(
                                              fontSize: 26.0,
                                              // color: colorScheme.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8.0),
                                      Text(
                                        '请先启动后再选择',
                                        style: TextStyle(
                                            fontSize: theme
                                                .textTheme.bodySmall?.fontSize,
                                            color: theme.colorScheme.secondary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(width: 6.0),
                      // 订阅信息
                      Expanded(
                        child: buildSubscribeCard(context, sub, flowData),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6.0),
                IntrinsicHeight(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          // mainAxisSize: MainAxisSize.max,
                          children: [
                            Expanded(
                              child: SizedBox(
                                width: double.infinity,
                                child: Card(
                                    elevation: 0.0,
                                    child: InkWell(
                                      onTap: () {
                                        goRouter.replace('/store');
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: const ListTile(
                                        contentPadding: EdgeInsets.symmetric(
                                            horizontal: 14.0),
                                        title: Text('升级套餐'),
                                        trailing:
                                            Icon(Icons.rocket_launch_outlined),
                                      ),
                                    )),
                              ),
                            ),
                            const SizedBox(height: 6.0),
                            Expanded(
                              child: SizedBox(
                                width: double.infinity,
                                child: Card(
                                  elevation: 0.0,
                                  child: InkWell(
                                    onTap: () {
                                      store.toggleBottomNav();
                                      Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (_) =>
                                                      const InvitePage()))
                                          .then((_) => store.toggleBottomNav());
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: const ListTile(
                                      contentPadding: EdgeInsets.symmetric(
                                          horizontal: 14.0),
                                      title: Text('邀请返利'),
                                      trailing: Icon(Icons.people_outline),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6.0),
                      // TODO: 剩余流量不会自动更新
                      Expanded(
                        child: buildSubFlowCard(context, sub, flowData),
                      ),
                    ],
                  ),
                ),
              ] else
                ...[]
            ] else ...[
              const Spacer(),
              IconButton.filled(
                icon: const Icon(Icons.connect_without_contact),
                onPressed: () => goRouter.push('/auth/login'),
                iconSize: connectIconSize,
                padding: const EdgeInsets.all(20.0),
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.secondary,
                ),
              ),
              TextButton(
                onPressed: () => goRouter.push('/auth/login'),
                child: Text(
                  '请先登录 ~，戳我！',
                  style: TextStyle(color: theme.colorScheme.secondary),
                ),
              ),
              const SizedBox(
                width: double.infinity,
              ),
              const Spacer(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButton(BuildContext context) {
    SingboxState sb = Provider.of<SingboxState>(context);
    final GlobalStore store = Provider.of<GlobalStore>(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme color = theme.colorScheme;

    final now = DateTime.now().millisecondsSinceEpoch;
    final expAt =
        DateTime.fromMillisecondsSinceEpoch((store.sub?.expiredAt ?? 0) * 1000);
    final exp =
        ((expAt.millisecondsSinceEpoch - now) / (1000 * 60 * 60 * 24)).floor();

    final isStarting = sb.status == const SingboxStatus.starting();
    final isStopping = sb.status == const SingboxStatus.stopping();
    final shouldDisableButton = isStopping || (sb.cd && !isStarting);

    return AnimatedBuilder(
        animation: Listenable.merge([
          _pulseAnimation,
          _rotationAnimation,
          _scaleAnimation,
          _rippleAnimation,
        ]),
        builder: (context, child) {
          return Transform.scale(
              scale: _scaleAnimation.value,
              child: Stack(alignment: Alignment.center, children: [
                // 外层脉冲光环
                if (isStared && !isLoading)
                  Transform.scale(
                    scale: _pulseAnimation.value,
                    child: Container(
                      width: connectIconSize + 40,
                      height: connectIconSize + 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: color.primary.withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                    ),
                  ),

                // 连接成功时的扩散圆环
                if (_rippleAnimation.value > 0)
                  Transform.scale(
                    scale: _rippleAnimation.value * 2,
                    child: Container(
                      width: connectIconSize + 40,
                      height: connectIconSize + 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: color.primary
                              .withOpacity(1 - _rippleAnimation.value),
                          width: 3,
                        ),
                      ),
                    ),
                  ),

                // 主要按钮容器
                Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(50),
                      boxShadow: [
                        BoxShadow(
                          color: isStared
                              ? color.primary.withOpacity(0.4)
                              : color.secondary.withOpacity(0.2),
                          spreadRadius: isStared ? 8 : 3,
                          blurRadius: isStared ? 25 : 15,
                          offset: const Offset(0, 3),
                        ),
                        // 内阴影效果
                        if (isStared)
                          BoxShadow(
                            color: Colors.white.withOpacity(0.1),
                            spreadRadius: -2,
                            blurRadius: 10,
                            offset: const Offset(0, -2),
                          ),
                      ],
                    ),
                    child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: isStared
                              ? RadialGradient(
                                  colors: [
                                    color.primary.withOpacity(0.9),
                                    color.primary,
                                    color.primary.withBlue(
                                      (color.primary.blue * 0.8).round(),
                                    ),
                                  ],
                                )
                              : LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    color.secondary.withOpacity(0.8),
                                    color.secondary,
                                  ],
                                ),
                        ),
                        child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                                borderRadius: BorderRadius.circular(50),
                                onTapDown: (_) {
                                  _scaleController.forward();
                                  HapticFeedback.lightImpact();
                                },
                                onTapUp: (_) {
                                  _scaleController.reverse();
                                },
                                onTapCancel: () {
                                  _scaleController.reverse();
                                },
                                onTap: shouldDisableButton
                                    ? null
                                    : () async {
                                        // 触发旋转动画
                                        _rotationController.forward().then((_) {
                                          _rotationController.reset();
                                        });

                                        // 强烈触觉反馈
                                        HapticFeedback.mediumImpact();

                                        if (store.sub?.plan?.name.isEmpty ==
                                                true ||
                                            exp <= 0) {
                                          // 错误状态的动画
                                          _scaleController.forward().then((_) {
                                            _scaleController.reverse();
                                          });

                                          showDialog(
                                            context: context,
                                            builder: (context) {
                                              return AlertDialog(
                                                title: const Text('错误'),
                                                content:
                                                    const Text('未购买套餐或套餐已过期！'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.of(context)
                                                            .pop(),
                                                    child: const Text('取消'),
                                                  ),
                                                  TextButton(
                                                    onPressed: () {
                                                      Navigator.of(context)
                                                          .pop();
                                                      context.go('/store');
                                                    },
                                                    child: const Text('购买新套餐'),
                                                  ),
                                                ],
                                              );
                                            },
                                          );
                                        } else {
                                          // 成功连接时触发扩散动画
                                          if (!isStared && !isStarting) {
                                            _rippleController
                                                .forward()
                                                .then((_) {
                                              _rippleController.reset();
                                            });

                                            setState(() {
                                              sb.cd = true;
                                            });
                                            print('isLoading: $isLoading');
                                            await Future.delayed(
                                                const Duration(seconds: 1));
                                          }
                                          sb.toggleService();
                                        }
                                      },
                                child: Container(
                                    width: connectIconSize + 40,
                                    height: connectIconSize + 40,
                                    child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          // 背景渐变圆圈
                                          Container(
                                            width: connectIconSize + 30,
                                            height: connectIconSize + 30,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: RadialGradient(
                                                colors: [
                                                  Colors.white.withOpacity(0.1),
                                                  Colors.transparent,
                                                ],
                                              ),
                                            ),
                                          ),
                                          // 主图标
                                          if (isLoading)
                                            Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                // 旋转的外环
                                                Transform.rotate(
                                                  angle:
                                                      _rotationAnimation.value *
                                                          2 *
                                                          3.14159,
                                                  child: SizedBox(
                                                    width: connectIconSize + 10,
                                                    height:
                                                        connectIconSize + 10,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 3.0,
                                                      valueColor:
                                                          AlwaysStoppedAnimation<
                                                              Color>(
                                                        Colors.white
                                                            .withOpacity(0.8),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                // 内部脉冲圆点
                                                AnimatedContainer(
                                                  duration: const Duration(
                                                      milliseconds: 500),
                                                  width: 20,
                                                  height: 20,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: Colors.white
                                                        .withOpacity(
                                                      0.5 +
                                                          (_pulseAnimation
                                                                      .value -
                                                                  1.0) *
                                                              5,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            )
                                          else
                                            AnimatedSwitcher(
                                              duration: const Duration(
                                                  milliseconds: 300),
                                              transitionBuilder:
                                                  (child, animation) {
                                                return ScaleTransition(
                                                  scale: animation,
                                                  child: RotationTransition(
                                                    turns: animation,
                                                    child: child,
                                                  ),
                                                );
                                              },
                                              child: Icon(
                                                isStared
                                                    ? Icons.public
                                                    : Icons.public_off,
                                                key: ValueKey(isStared),
                                                size: connectIconSize * 0.8,
                                                color: Colors.white,
                                                shadows: [
                                                  Shadow(
                                                    color: Colors.black
                                                        .withOpacity(0.3),
                                                    offset: const Offset(2, 2),
                                                    blurRadius: 4,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          // 连接状态指示器
                                          if (isStared && !isLoading)
                                            Positioned(
                                              bottom: 5,
                                              right: 5,
                                              child: Container(
                                                width: 12,
                                                height: 12,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: Colors.green,
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: Colors.green
                                                          .withOpacity(0.6),
                                                      spreadRadius: 2,
                                                      blurRadius: 6,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                        ]))))))
              ]));
        });
  }
}
