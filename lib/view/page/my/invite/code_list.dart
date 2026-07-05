import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/types/invite.dart';
import 'package:phantom/view/widget/copy_btn.dart';
import 'package:phantom/gen/translations.g.dart';

final inviteService = InviteService();

class CodeList extends StatefulWidget {
  CodeList(
      {super.key,
      List<InviteCode>? inviteCode,
      required this.onInviteCodeCreated})
      : inviteCode = inviteCode ?? [];

  final List<InviteCode> inviteCode;
  final AsyncCallback onInviteCodeCreated;

  @override
  State<CodeList> createState() => _CodeListState();
}

class _CodeListState extends State<CodeList> {
  bool addLoading = false;

  Future<void> createInviteCode() async {
    try {
      setState(() {
        addLoading = true;
      });
      await inviteService.createInviteCode();
      widget.onInviteCodeCreated();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.invite.codeList.createSuccess),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      setState(() {
        addLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(8)), // 设置圆角半径
            child: Container(
              color: theme.colorScheme.surfaceContainer,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    t.invite.codeList.myCodes,
                    style: TextStyle(
                      fontSize: theme.textTheme.titleMedium?.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  addLoading
                      ? const FilledButton.tonal(
                          onPressed: null,
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                        )
                      : FilledButton.tonalIcon(
                          onPressed: () {
                            createInviteCode();
                          },
                          icon: Icon(
                            Icons.add,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          label: Text(
                            t.invite.codeList.addNew,
                            style: TextStyle(
                              fontSize: theme.textTheme.titleSmall?.fontSize,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        )
                ],
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: widget.inviteCode.isNotEmpty
                ? DataTable(
                    columnSpacing: 0,
                    columns: [
                      DataColumn(
                        label: Expanded(
                          child: Text(t.invite.codeList.code),
                        ),
                      ),
                      DataColumn(
                        label: Expanded(
                          child: Text(t.invite.codeList.action),
                        ),
                      ),
                    ],
                    rows: [
                      ...widget.inviteCode.map((code) {
                        return DataRow(cells: [
                          DataCell(Text(code.code)),
                          DataCell(CopyButton(text: code.code)),
                        ]);
                      })
                    ],
                  )
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(t.invite.codeList.empty),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
