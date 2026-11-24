import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';

/// 弹出套餐续费与流量包规则说明底栏弹窗
void showNanoStoreRulesSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const NanoStoreRulesSheet(),
  );
}

class NanoStoreRulesSheet extends StatelessWidget {
  const NanoStoreRulesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
        maxWidth: 520,
      ),
      margin: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: NanoStoreTheme.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 顶栏拖动把手
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: NanoStoreTheme.primaryLine,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    t.store.rulesSheet.title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: NanoStoreTheme.text,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20, color: NanoStoreTheme.textSub),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: NanoStoreTheme.primaryLine),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionHeader(t.store.rulesSheet.sec1Header),
                    _buildParagraph(
                      t.store.rulesSheet.sec1Para,
                    ),
                    const SizedBox(height: 6),
                    _buildBullet(t.store.rulesSheet.sec1B1Label, t.store.rulesSheet.sec1B1Desc),
                    _buildBullet(t.store.rulesSheet.sec1B2Label, t.store.rulesSheet.sec1B2Desc),
                    _buildExampleBox(
                      t.store.rulesSheet.sec1Example,
                    ),
                    const SizedBox(height: 18),
                    _buildSectionHeader(t.store.rulesSheet.sec2Header),
                    _buildParagraph(
                      t.store.rulesSheet.sec2Para,
                    ),
                    const SizedBox(height: 6),
                    _buildBullet(t.store.rulesSheet.sec2B1Label, t.store.rulesSheet.sec2B1Desc),
                    _buildBullet(t.store.rulesSheet.sec2B2Label, t.store.rulesSheet.sec2B2Desc),
                    _buildBullet(t.store.rulesSheet.sec2B3Label, t.store.rulesSheet.sec2B3Desc),
                    _buildBullet(t.store.rulesSheet.sec2B4Label, t.store.rulesSheet.sec2B4Desc),
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      padding: const EdgeInsets.all(12),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: NanoStoreTheme.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Text(
                            t.store.rulesSheet.sec2FormulaTitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: NanoStoreTheme.textSub,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t.store.rulesSheet.sec2Formula,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: NanoStoreTheme.primaryDeep,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    _buildExampleBox(
                      t.store.rulesSheet.sec2Example,
                    ),
                    const SizedBox(height: 18),
                    _buildSectionHeader(t.store.rulesSheet.sec3Header),
                    _buildParagraph(
                      t.store.rulesSheet.sec3Para,
                    ),
                    const SizedBox(height: 6),
                    _buildBullet(t.store.rulesSheet.sec3B1Label, t.store.rulesSheet.sec3B1Desc),
                    _buildBullet(t.store.rulesSheet.sec3B2Label, t.store.rulesSheet.sec3B2Desc),
                    _buildBullet(t.store.rulesSheet.sec3B3Label, t.store.rulesSheet.sec3B3Desc),
                    _buildBullet(t.store.rulesSheet.sec3B4Label, t.store.rulesSheet.sec3B4Desc),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: NanoStoreTheme.btnGradient,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: NanoStoreTheme.primary.withValues(alpha: 0.25),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      t.store.rulesSheet.understood,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: NanoStoreTheme.text,
        ),
      ),
    );
  }

  Widget _buildParagraph(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        color: NanoStoreTheme.textSub,
        height: 1.5,
      ),
    );
  }

  Widget _buildBullet(String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, left: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 7, right: 8),
            width: 4,
            height: 4,
            decoration: const BoxDecoration(
              color: NanoStoreTheme.primaryDeep,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 13,
                  color: NanoStoreTheme.textSub,
                  height: 1.5,
                ),
                children: [
                  TextSpan(
                    text: title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: NanoStoreTheme.text,
                    ),
                  ),
                  TextSpan(text: desc),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExampleBox(String text) {
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.all(12),
      width: double.infinity,
      decoration: BoxDecoration(
        color: NanoStoreTheme.primarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: NanoStoreTheme.textSub,
          height: 1.6,
        ),
      ),
    );
  }
}
