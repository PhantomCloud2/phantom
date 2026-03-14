import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/types/user.dart';
import 'package:phantom/view/page/daily_checkin/index.dart';
import 'package:phantom/view/page/home/widget/data_card.dart';
import 'package:phantom/view/page/more/features/apply_agent.dart';
import 'package:phantom/view/page/my/change_pwd.dart';
import 'package:phantom/view/page/my/invite/index.dart';
import 'package:phantom/view/page/my/order.dart';
import 'package:phantom/view/page/my/ticket/index.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/store/providers.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:phantom/view/page/my/settings/index.dart';

final userService = UserService();
const _officialChannelUrl = 'https://t.me/+KkJpoRlvXbgzZDc1';

class MyInfoPage extends ConsumerStatefulWidget {
  const MyInfoPage({super.key});

  @override
  ConsumerState<MyInfoPage> createState() => _MyInfoPageState();
}

class _MyInfoPageState extends ConsumerState<MyInfoPage> {
  List<String> imgList = [
    "https://kycloud3.koyoo.cn/202507310988720250731010313385.jpg",
    "https://g.gtimg.cn/music/photo_new/T053XD01000fDYSK0ZvIKf.jpg",
    "https://kycloud3.koyoo.cn/2025073196016202507310105442120.jpg",
    "https://g.gtimg.cn/music/photo_new/T053XD01004ETFl73qzuGt.jpg",
    "https://kycloud3.koyoo.cn/202507316e56c202507310110439476.png",
    "https://g.gtimg.cn/music/photo_new/T053XD01000eumPW2VzfBk.jpg",
    "https://kycloud3.koyoo.cn/20250731f2d2820250731011733325.png",
    "https://g.gtimg.cn/music/photo_new/T053XD01000nyb7u3ZwPA8.png",
    "https://kycloud3.koyoo.cn/202507312db9d202507310117537805.jpg",
    "https://g.gtimg.cn/music/photo_new/T053XD01001uXcoJ0NzyaL.jpg",
    "https://kycloud3.koyoo.cn/2025073147629202507310118205487.jpg",
    "https://g.gtimg.cn/music/photo_new/T053XD010029Kc8r2weatK.png",
    "https://kycloud3.koyoo.cn/202507316cc8e202507310118405629.jpg",
    "https://g.gtimg.cn/music/photo_new/T053XD01002FfLkw4NmPhM.png",
    "https://kycloud3.koyoo.cn/2025073127368202507310119526518.png",
    "https://g.gtimg.cn/music/photo_new/T053XD01004b3l4N1Zj4Vg.jpg",
    "https://kycloud3.koyoo.cn/2025073172c57202507310120217783.jpg",
    "https://g.gtimg.cn/music/photo_new/T053XD01004deuaG4N49wb.png",
  ];
  final random = Random();

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(globalStoreProvider);
    UserInfo? u = store.userInfo;
    Subscribe? sub = store.sub;
    final expAt =
        DateTime.fromMillisecondsSinceEpoch((sub?.expiredAt ?? 0) * 1000);
    final avatar = u?.email.split('@')[1] == 'qq.com'
        ? 'https://q1.qlogo.cn/g?b=qq&s=640&nk=${u?.email.split('@').first}'
        : 'https://www.loliapi.com/acg/pp/';

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 头部区域 - 包含背景图片
            _buildHeader(context, store, u, sub, expAt, avatar),

            Transform.translate(
              offset: const Offset(0, -35), // 向上偏移，与头部融合
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDataCard(context, store, u, sub),
                  _buildGridMenu(context, store),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, GlobalStore store, u, sub,
      DateTime expAt, String avatar) {
    final theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final imgSrc = imgList[random.nextInt(imgList.length)];
    return Container(
      height: 220,
      decoration: BoxDecoration(
          image: DecorationImage(
            image: NetworkImage(imgSrc),
            fit: BoxFit.cover,
          ),
          color: colorScheme.primary.withOpacity(0.1),
          borderRadius:
              const BorderRadius.vertical(bottom: Radius.circular(32))),
      child: Stack(
        children: [
          // 底部渐变遮罩，与下方背景融合
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 80,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    colorScheme.surface,
                  ],
                ),
              ),
            ),
          ),
          // 整体暗色遮罩

          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withOpacity(0.4),
                  Colors.black.withOpacity(0.2),
                  Colors.transparent,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          // 用户信息
          // SafeArea 组件用于确保内容不会被系统UI(如状态栏、底部导航栏等)遮挡
          // 它会自动添加内边距来避开这些系统UI区域
          // 在本例中用于确保用户信息显示在安全区域内
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 40, 20, 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 35,
                          backgroundImage: NetworkImage(avatar),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (store.isLogin) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.3)),
                                ),
                                child: Text(
                                  'Hi，${u?.email}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                (sub?.planId != null || sub?.planId != 0)
                                    ? '${t.my.expTime}: ${expAt.toString().split(' ')[0]}'
                                    : t.my.noBuy,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ] else ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.3)),
                                ),
                                child: Text(
                                  'Oi, ${t.menu.needLogin}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ]
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDataCard(
      BuildContext context, GlobalStore store, UserInfo? u, Subscribe? sub) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final expAt =
        DateTime.fromMillisecondsSinceEpoch((sub?.expiredAt ?? 0) * 1000);
    final exp =
        ((expAt.millisecondsSinceEpoch - now) / (1000 * 60 * 60 * 24)).floor();
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colorScheme.surface.withOpacity(0.6),
            colorScheme.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // 流量和使用统计
            Row(
              children: [
                Expanded(
                  child: buildDataItem(
                    context,
                    t.my.planLevel,
                    store.isLogin
                        ? sub?.plan?.name != null
                            ? '${sub?.plan?.name}'
                            : t.my.notPurchased
                        : t.my.notPurchased,
                    Icons.cloud_outlined,
                    Colors.blue,
                  ),
                ),
                Container(
                  width: 1,
                  height: 60,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: colorScheme.outline.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(0.5),
                  ),
                ),
                Expanded(
                    child: store.isLogin
                        ? sub?.expiredAt == null
                            ? buildDataItem(
                                context,
                                t.my.daysToExpire,
                                t.my.permanentValid,
                                Icons.diamond_outlined,
                                const Color.fromARGB(255, 143, 24, 255),
                              )
                            : (sub?.plan != null && exp >= 0)
                                ? buildDataItem(
                                    context,
                                    t.my.daysToExpire,
                                    '$exp ${t.my.days}',
                                    Icons.schedule_outlined,
                                    exp > 7 ? Colors.green : Colors.orange,
                                  )
                                : buildDataItem(
                                    context,
                                    t.my.expired,
                                    sub?.expiredAt == 0
                                        ? '0 ${t.my.days}'
                                        : '${exp.abs()} ${t.my.days}',
                                    Icons.schedule_outlined,
                                    Colors.red,
                                  )
                        : buildDataItem(
                            context,
                            t.my.expTime,
                            t.my.expired,
                            Icons.schedule_outlined,
                            Colors.red,
                          )),
                Container(
                  width: 1,
                  height: 60,
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: colorScheme.outline.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(0.5),
                  ),
                ),
                Expanded(
                  child: buildDataItem(
                    context,
                    t.my.remainingTraffic,
                    '${store.flowData['remainFlow']} GB',
                    Icons.data_usage_outlined,
                    colorScheme.secondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridMenu(BuildContext context, GlobalStore store) {
    final goRouter = GoRouter.of(context);

    final loginMenuItems = [
      _MenuItem(t.menu.more.finance.order, Icons.assignment, Colors.blue, () {
        store.toggleBottomNav();
        Navigator.push(
                context, MaterialPageRoute(builder: (_) => const MyOrder()))
            .then((_) => store.toggleBottomNav());
      }),
      _MenuItem(t.my.menu.changePassword, Icons.lock, Colors.orange, () {
        store.toggleBottomNav();
        Navigator.push(
                context, MaterialPageRoute(builder: (_) => const ChangePwd()))
            .then((_) => store.toggleBottomNav());
      }),
      _MenuItem(t.menu.invite, Icons.monetization_on, Colors.green, () {
        store.toggleBottomNav();
        Navigator.push(
                context, MaterialPageRoute(builder: (_) => const InvitePage()))
            .then((_) => store.toggleBottomNav());
      }),
      _MenuItem(t.menu.dailyCheckIn, Icons.emoji_symbols, Colors.purple,
          () async {
        store.toggleBottomNav();
        Navigator.push(context,
                MaterialPageRoute(builder: (_) => const DailyCheckinPage()))
            .then((_) => store.toggleBottomNav());
      }),
      _MenuItem(t.menu.more.features.officialWebsite, Icons.public, Colors.red,
          () async {
        final u = Uri.parse(store.owUrl);
        await launchUrl(u, mode: LaunchMode.platformDefault);
        // store.showAlert(context, t.my.comingSoon);
      }),
      _MenuItem(t.menu.more.features.applyAgent, Icons.handshake, Colors.purple,
          () {
        store.toggleBottomNav();
        Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ApplyAgentPage()))
            .then((_) => store.toggleBottomNav());
      }),
      _MenuItem(t.menu.more.support.cs, Icons.contact_phone, Colors.red,
          () async {
        final queryParameters = {
          'email': store.userInfo?.email ?? '',
          'Plan': store.sub?.plan?.name ?? '',
          'Balance': store.userInfo?.balance.toString() ?? '',
          'ExpireTime': DateTime.fromMillisecondsSinceEpoch(
                  (store.sub?.expiredAt ?? 0) * 1000)
              .toString()
              .split('.')[0],
          'UsedTraffic': store.flowData['usedFlow'].toString(),
          'AllTraffic': store.flowData['totalFlow'].toString(),
        };
        final u =
            Uri.parse(store.chatUrl).replace(queryParameters: queryParameters);
        await launchUrl(u, mode: LaunchMode.platformDefault);
      }),
      _MenuItem(t.menu.more.support.channel, Icons.campaign, Colors.indigo,
          () async {
        await launchUrl(
          Uri.parse(_officialChannelUrl),
          mode: LaunchMode.platformDefault,
        );
      }),
      _MenuItem(t.menu.more.support.ticket, Icons.comment_bank, Colors.purple,
          () {
        store.toggleBottomNav();
        Navigator.push(context,
                MaterialPageRoute(builder: (_) => const TicketListPage()))
            .then((_) => store.toggleBottomNav());
      }),
      _MenuItem(t.my.menu.appSettings, Icons.settings, Colors.grey, () {
        store.toggleBottomNav();
        Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsPage()))
            .then((_) => store.toggleBottomNav());
      }),
    ];

    final guestMenuItems = [
      _MenuItem(t.my.menu.login, Icons.login_outlined, Colors.blue, () {
        goRouter.push('/auth/login');
      }),
      _MenuItem(t.my.menu.register, Icons.sports_martial_arts, Colors.green,
          () {
        goRouter.push('/auth/register');
      }),
      _MenuItem(
          t.menu.more.support.cs, Icons.contact_phone_outlined, Colors.red,
          () async {
        final u = Uri.parse(store.chatUrl);
        await launchUrl(u, mode: LaunchMode.platformDefault);
      }),
      _MenuItem(t.menu.more.support.channel, Icons.campaign_outlined,
          Colors.indigo, () async {
        await launchUrl(
          Uri.parse(_officialChannelUrl),
          mode: LaunchMode.platformDefault,
        );
      }),
      _MenuItem(t.my.menu.appSettings, Icons.settings_outlined, Colors.grey,
          () {
        store.toggleBottomNav();
        Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsPage()))
            .then((_) => store.toggleBottomNav());
      }),
    ];

    final menuItems = store.isLogin ? loginMenuItems : guestMenuItems;

    return Container(
      // margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.2,
        ),
        itemCount: menuItems.length,
        itemBuilder: (context, index) {
          final item = menuItems[index];
          return _buildGridItem(context, item);
        },
      ),
    );
  }

  Widget _buildGridItem(BuildContext context, _MenuItem item) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              item.icon,
              size: 34,
              // color: item.color,
            ),
            const SizedBox(height: 12),
            Text(
              item.title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuItem {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  _MenuItem(this.title, this.icon, this.color, this.onTap);
}
