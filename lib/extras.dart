import 'lang.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'main.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: [Home(), ListPage('vip', key: ValueKey('vip')), ListPage('history', key: ValueKey('history'))][i],
        bottomNavigationBar: NavigationBar(
            selectedIndex: i,
            onDestinationSelected: (v) => setState(() => i = v),
            destinations: [
              NavigationDestination(icon: Icon(Icons.home_outlined), label: tr('Home')),
              NavigationDestination(icon: Icon(Icons.star_outline), label: tr('VIP contacts')),
              NavigationDestination(icon: Icon(Icons.history), label: tr('History')),
            ]),
      );
}

class ListPage extends StatefulWidget {
  const ListPage(this.type, {super.key});
  final String type;
  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> with WidgetsBindingObserver {
  List items = [];
  bool get vip => widget.type == 'vip';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) load();
  }

  Future<void> load() async {
    final raw = await calls.invokeMethod<String>('get', widget.type) ?? '[]';
    if (mounted) setState(() => items = jsonDecode(raw));
  }

  Future<void> save() async {
    setState(() {});
    await calls.invokeMethod('set', [widget.type, jsonEncode(items)]);
  }

  Future<void> addContact() async {
    final c = await calls.invokeMapMethod<String, String>('pickContact');
    if (c == null) return;
    items.add(c);
    await save();
  }

  String when(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day}/${d.month}  ${TimeOfDay.fromDateTime(d).format(context)}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            backgroundColor: brand,
            foregroundColor: Colors.white,
            title: Text(vip ? tr('VIP contacts') : tr('Declined calls')),
            actions: [
              if (!vip && items.isNotEmpty)
                IconButton(
                    tooltip: tr('Clear history'),
                    onPressed: () {
                      items = [];
                      save();
                    },
                    icon: Icon(Icons.delete_sweep_outlined)),
            ]),
        floatingActionButton: vip
            ? FloatingActionButton.extended(
                onPressed: addContact,
                icon: Icon(Icons.person_add),
                label: Text(tr('Add contact')))
            : null,
        body: items.isEmpty
            ? Center(
                child: Text(vip
                    ? tr('Add family members whose calls should always ring')
                    : tr('No calls declined yet')))
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final x = items[i];
                  return ListTile(
                    leading: CircleAvatar(
                        backgroundColor: vip ? Color(0xFFE8710A) : pink,
                        foregroundColor: Colors.white,
                        child: Icon(vip ? Icons.star : Icons.phone_missed)),
                    title: Text(vip ? x['name'] : x['number']),
                    subtitle: Text(vip
                        ? x['number']
                        : '${when(x['time'])}  \u2022  ${tr(x['status'])}'),
                    trailing: vip
                        ? IconButton(
                            tooltip: tr('Remove'),
                            icon: Icon(Icons.close),
                            onPressed: () {
                              items.removeAt(i);
                              save();
                            })
                        : null,
                  );
                }),
      );
}
