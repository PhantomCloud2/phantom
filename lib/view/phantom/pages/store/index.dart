import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/view/phantom/pages/home/widget/stat.dart';
import 'package:phantom/view/phantom/pages/store/widget/item_card.dart';

class StorePage extends ConsumerStatefulWidget {
  const StorePage({super.key});

  @override
  ConsumerState<StorePage> createState() => _StorePageState();
}

class _StorePageState extends ConsumerState<StorePage> {
  List<Plan> get plans => ref.read(catalogControllerProvider).state.data ?? [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        fetchPlans();
      }
    });
  }

  Future<void> fetchPlans() async {
    try {
      await ref.read(catalogControllerProvider).refresh();
    } catch (e) {
      if (mounted) {
        // 检查状态是否仍然挂载
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(describeError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(catalogControllerProvider);
    final store = ref.watch(globalStoreProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.store.pageTitle),
        actions: [
          IconButton(
            onPressed: () {
              context.push('/order');
            },
            icon: const Icon(Icons.assignment_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await fetchPlans(); // 强制刷新
        },
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 0),
              child: plans.isNotEmpty
                  ? Column(
                      children: [
                        if (store.stat.isNotEmpty) ...[const Stat(t: false)],
                        Expanded(
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: plans.length,
                            itemBuilder: (context, index) {
                              final plan = plans[index];
                              return ItemCard(plan: plan);
                            },
                          ),
                        ),
                      ],
                    )
                  : const Padding(
                      padding: EdgeInsets.all(10.0),
                      child: Center(child: CircularProgressIndicator()),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
