import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:crisp_chat/crisp_chat.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/view/page/my/change_pwd.dart';
import 'package:phantom/view/page/my/crisp.dart';
// import 'package:phantom/view/page/my/crisp.dart';
import 'package:phantom/view/page/my/invite/index.dart';
import 'package:phantom/view/page/my/order.dart';
import 'package:phantom/view/page/my/ticket/index.dart';
import 'package:provider/provider.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'package:url_launcher/url_launcher.dart';
import 'package:phantom/view/page/my/settings/index.dart';

final userService = UserService();

class MyInfoPage extends StatefulWidget {
  const MyInfoPage({super.key});

  @override
  State<MyInfoPage> createState() => _MyInfoPageState();
}

class _MyInfoPageState extends State<MyInfoPage> {
  // Subscribe subscribe = Subscribe(
  //     planId: null,
  //     token: '',
  //     u: 0,
  //     d: 0,
  //     expiredAt: 0,
  //     transferEnable: 0,
  //     email: '',
  //     uuid: '',
  //     plan: null,
  //     subscribeUrl: '',
  //     resetDay: null);

  @override
  void initState() {
    super.initState();
    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   final store = Provider.of<GlobalStore>(context, listen: false);
    //   if (store.isLogin) getSb(store);
    // });
  }

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<GlobalStore>(context);
    var u = store.userInfo;

    final sub = store.sub;
    final expAt =
        DateTime.fromMillisecondsSinceEpoch((sub?.expiredAt ?? 0) * 1000);
    final flowData = store.flowData;
    final rF = flowData['remainFlow']!;

    return Scaffold(
      body: Column(
        children: [
          Container(
            height: 220,
            decoration: BoxDecoration(
              image: const DecorationImage(
                image: NetworkImage(
                    'https://s1.locimg.com/2024/12/21/2dc6850c9dba9.jpg'),
                fit: BoxFit.cover,
              ),
              gradient: LinearGradient(
                colors: [Theme.of(context).primaryColor, Colors.transparent],
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 100,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withOpacity(0),
                          Theme.of(context).cardColor,
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 120, 16, 0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundImage: NetworkImage(
                            'https://q1.qlogo.cn/g?b=qq&s=640&nk=${u?.email.split('@').first}'),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (store.isLogin) ...[
                            Text(
                              'Hi，${u?.email}',
                              style: TextStyle(
                                color: const Color.fromARGB(255, 255, 255, 255),
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    offset: const Offset(1, 1),
                                    blurRadius: 3.0,
                                    color: Colors.black.withOpacity(0.5),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              (sub?.planId != null || sub?.planId != 0)
                                  ? '到期时间：${expAt.toString().split(' ')[0]}'
                                  : '未购买任何套餐',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.9),
                                shadows: [
                                  Shadow(
                                    offset: const Offset(1, 1),
                                    blurRadius: 2.0,
                                    color: Colors.black.withOpacity(0.3),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                                (sub?.planId != null || sub?.planId != 0)
                                    ? '钱包余额：${((u?.balance ?? 0) / 100).toStringAsFixed(2)} ${store.uC?.currencySymbol}'
                                    : '',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.9),
                                  shadows: [
                                    Shadow(
                                      offset: const Offset(1, 1),
                                      blurRadius: 2.0,
                                      color: Colors.black.withOpacity(0.3),
                                    ),
                                  ],
                                )),
                          ] else ...[
                            Text(
                              'Oi，请先登录 ~',
                              style: TextStyle(
                                color: const Color.fromARGB(255, 255, 255, 255),
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    offset: const Offset(1, 1),
                                    blurRadius: 3.0,
                                    color: Colors.black.withOpacity(0.5),
                                  ),
                                ],
                              ),
                            ),
                          ]
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ColMenus(store: store),
        ],
      ),
    );
  }
}

class ColMenus extends StatefulWidget {
  const ColMenus({
    super.key,
    required this.store,
  });

  final GlobalStore store;

  @override
  State<ColMenus> createState() => _ColMenusState();
}

class _ColMenusState extends State<ColMenus> {
  String? currentVersion = '';
  String? newVersion = '';
  String? downloadUrl = '';

  bool checkLoading = false;

  @override
  Widget build(BuildContext context) {
    final goRouter = GoRouter.of(context);
    return Expanded(
      child: ListView(
        children: [
          if (widget.store.isLogin) ...[
            ListTile(
              title: const Text('我的订单'),
              leading: const Icon(Icons.assignment_outlined),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                widget.store.toggleBottomNav();
                Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const MyOrder()))
                    .then((_) => widget.store.toggleBottomNav());
              },
            ),
            ListTile(
              title: const Text('修改密码'),
              leading: const Icon(Icons.lock_outline),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                widget.store.toggleBottomNav();
                Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const ChangePwd()))
                    .then((_) => widget.store.toggleBottomNav());
              },
            ),
            ListTile(
              title: const Text('邀请赚钱'),
              leading: const Icon(Icons.monetization_on_outlined),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                widget.store.toggleBottomNav();
                Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const InvitePage()))
                    .then((_) => widget.store.toggleBottomNav());
              },
            ),
            // ListTile(
            //   title: const Text('使用帮助'),
            //   leading: const Icon(Icons.help_outline),
            //   trailing: const Icon(Icons.chevron_right),
            //   onTap: () {},
            // ),
            ListTile(
              title: const Text('我的工单'),
              leading: const Icon(Icons.comment_bank_outlined),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                widget.store.toggleBottomNav();
                Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const TicketListPage()))
                    .then((_) => widget.store.toggleBottomNav());
              },
            ),
          ] else ...[
            ListTile(
              title: const Text('登录'),
              leading: const Icon(Icons.login_outlined),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => goRouter.push(
                '/auth/login',
              ),
            ),
            ListTile(
              title: const Text('注册'),
              leading: const Icon(Icons.sports_martial_arts),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => goRouter.push('/auth/register'),
            ),
          ],
          ListTile(
            title: const Text('联系客服'),
            leading: const Icon(Icons.contact_phone_outlined),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              // TODO: 还原
              // final u = Uri.parse(widget.store.chatUrl)
              //     .replace(queryParameters: queryParameters);
              // await launchUrl(u, mode: LaunchMode.inAppWebView);

              // widget.store.toggleBottomNav();
              // Navigator.push(
              //   context,
              //   MaterialPageRoute(builder: (_) => const CrispPage()),
              // ).then((_) => widget.store.toggleBottomNav());

              // 弃案
            },
          ),
          ListTile(
            title: const Text('应用设置'),
            leading: const Icon(Icons.settings_outlined),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              widget.store.toggleBottomNav();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              ).then((_) => widget.store.toggleBottomNav());
            },
          ),
        ],
      ),
    );
  }

  Future<void> openCrisp() async {
    final queryParameters = {
      'email': widget.store.userInfo?.email ?? '',
      'Plan': widget.store.sub?.plan?.name ?? '',
      'Balance': widget.store.userInfo?.balance.toString() ?? '',
      'ExpireTime': DateTime.fromMillisecondsSinceEpoch(
              (widget.store.sub?.expiredAt ?? 0) * 1000)
          .toString()
          .split('.')[0],
      'UsedTraffic': widget.store.flowData['usedFlow'].toString(),
      'AllTraffic': widget.store.flowData['totalFlow'].toString(),
    };

    final email = widget.store.userInfo?.email ?? '';

    CrispConfig config = CrispConfig(
      websiteID: widget.store.crispWebsiteID,
      user: User(
        email: email,
      ),
    );

    FlutterCrispChat.openCrispChat(config: config);

    queryParameters.forEach((k, v) {
      FlutterCrispChat.setSessionString(key: k, value: v);
    });

    await FlutterCrispChat.resetCrispChatSession();
  }
}
