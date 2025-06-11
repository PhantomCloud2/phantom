import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/singbox/model/singbox_outbound.dart';
// import 'package:phantom/singbox/service/singbox_service.dart';
// import 'package:provider/provider.dart';

class NodesPage extends StatefulWidget {
  final List<SingboxOutboundGroup> groups;
  final String initialSelected;
  final Function(String groupTag, String nodeTag) onSelect;

  const NodesPage(
      {required this.groups,
      required this.initialSelected,
      required this.onSelect,
      super.key});

  @override
  State<NodesPage> createState() => _NodesPageState();
}

class _NodesPageState extends State<NodesPage> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSelected;
  }

  @override
  Widget build(BuildContext context) {
    // final SingboxService sb = Provider.of<SingboxService>(context);
    final groups = widget.groups;
    return Scaffold(
      appBar: AppBar(
        title: const Text('节点选择'),
      ),
      body: ListView.builder(
        itemCount: groups.expand((group) => group.items).length,
        itemBuilder: (context, index) {
          final items = groups.expand((group) => group.items).toList();
          final e = items[index];
          return RadioListTile(
            value: e.tag,
            title: Row(
              children: [
                e.tag == "♻️ 自动选择"
                    ? const SizedBox()
                    : CountryFlag.fromCountryCode(
                        countryCodes[e.tag.split('-').first] ?? '',
                        height: 14,
                        width: 16),
                const SizedBox(
                  width: 4.0,
                ),
                Text(e.tag, style: const TextStyle(fontSize: 14.5)),
                const Spacer(),
                Text(
                  '${e.urlTestDelay > 999 ? '999' : e.urlTestDelay} 毫秒',
                  style: TextStyle(
                    color: e.urlTestDelay > 999
                        ? Colors.red
                        : e.urlTestDelay > 444
                            ? Colors.orange
                            : Colors.green,
                    fontSize: 12.0,
                  ),
                ),
              ],
            ),
            groupValue: _selected,
            onChanged: (value) {
              setState(() {
                _selected = value.toString();
              });
              widget.onSelect(
                  widget.groups
                      .firstWhere((group) => group.items.contains(e))
                      .tag,
                  value.toString());
            },
          );
        },
      ),
    );
    // return StreamBuilder(
    //     stream: sb.watchGroups(),
    //     builder: (context, snapshot) {
    //       List<SingboxOutboundGroup> groups = snapshot.data ?? widget.groups;

    //     });
  }
}
