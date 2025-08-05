import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/plan.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/types/plan.dart';
import 'package:phantom/view/page/home/widget/stat.dart';
import 'package:phantom/view/page/my/order.dart';
import 'package:phantom/view/page/store/widget/item_card.dart';
import 'package:provider/provider.dart';

final planService = PlanService();

class StorePage extends StatefulWidget {
  const StorePage({super.key});

  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  List<Plan> plans = [];

  @override
  void initState() {
    super.initState();
    fetchPlans();
  }

  Future<void> fetchPlans() async {
    try {
      final res = await planService.getPlans();
      setState(() {
        plans = res.data;
      });
    } catch (e) {
      if (mounted) {
        // 检查状态是否仍然挂载
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<GlobalStore>(context);
    final goRouter = GoRouter.of(context);
    final w = MediaQuery.of(context).size.width;
    // final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.store.pageTitle),
        actions: [
          IconButton(
            onPressed: () {
              if (w > 768) {
                goRouter.replace('/order');
              } else {
                store.toggleBottomNav();
                Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const MyOrder()))
                    .then((_) => store.toggleBottomNav());
              }
            },
            icon: const Icon(Icons.assignment_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await fetchPlans(); // 强制刷新
        },
        child: Builder(builder: (context) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 0),
            child: plans.isNotEmpty
                ? Column(
                    children: [
                      if (store.stat.isNotEmpty) ...[
                        const Stat(
                          t: false,
                        ),
                      ],
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: plans.length,
                          itemBuilder: (context, index) {
                            final plan = plans[index];
                            return ItemCard(plan: plan);
                          },
                        ),
                      )
                    ],
                  )
                : const Padding(
                    padding: EdgeInsets.all(10.0),
                    child: Center(child: CircularProgressIndicator()),
                  ),
            // child: SingleChildScrollView(
            //   child: plans.isNotEmpty
            //       ? GridView.builder(
            //           shrinkWrap: true, // 使 GridView 适应其父级
            //           physics:
            //               const NeverScrollableScrollPhysics(), // 禁用 GridView 的滚动
            //           gridDelegate:
            //               const SliverGridDelegateWithMaxCrossAxisExtent(
            //             maxCrossAxisExtent: 450, // 设置卡片的最大宽度
            //             childAspectRatio: 0.75,
            //             crossAxisSpacing: 10, // 卡片之间的水平间距
            //             mainAxisSpacing: 10, // 卡片之间的垂直间距
            //           ),
            //           itemCount: plans.length,
            //           itemBuilder: (context, index) {
            //             final plan = plans[index];
            //             return Padding(
            //               padding: const EdgeInsets.symmetric(vertical: 4),
            //               child: ItemCard(plan: plan),
            //             );
            //           },
            //         )
            //       : const Padding(
            //           padding: EdgeInsets.all(10.0),
            //           child: Center(
            //             child: CircularProgressIndicator(),
            //           ),
            //         ),
            // )
          );
        }),
      ),
    );
  }
}
