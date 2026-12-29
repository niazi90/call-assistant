import 'lang.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'extras.dart';
import 'fx.dart';

const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const calls = MethodChannel('calls');
const brand = Color(0xFF3346A8);
const violet = Color(0xFF4A5A8A);
const pink = Color(0xFF9C4A5F);

Color colorFor(String name) {
  final n = name.toLowerCase();
  if (n.contains('sleep') || n.contains('نیند') || n.contains('son')) return violet;
  if (n.contains('work') || n.contains('کام') || n.contains('kaam') || n.contains('office')) return Color(0xFFE8710A);
  if (n.contains('pray') || n.contains('نماز') || n.contains('namaz')) return Color(0xFF0E9F6E);
  if (n.contains('study') || n.contains('پڑھ') || n.contains('parh') || n.contains('class')) return pink;
  return Color(0xFF2F7DE1);
}
typedef Rule = Map<String, dynamic>;

ThemeData theme(Brightness b) {
  final s = ColorScheme.fromSeed(seedColor: brand, brightness: b);
  return ThemeData(
    colorScheme: s,
    scaffoldBackgroundColor:
        b == Brightness.light ? Color(0xFFF4F4F1) : Color(0xFF121413),
    navigationBarTheme: NavigationBarThemeData(
        backgroundColor: s.surface,
        indicatorColor: brand.withValues(alpha: 0.22)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: brand,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)))),
    chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8))),
    cardTheme: CardThemeData(
        elevation: 6,
        shadowColor: Color(0x553346A8),
        color: s.surface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: s.outlineVariant.withValues(alpha: 0.4)))),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
            minimumSize: Size.fromHeight(52),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)))),
    snackBarTheme:
        SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  lang.value = await calls.invokeMethod<String>('get', 'lang') ?? 'en';
  runApp(ValueListenableBuilder(
    valueListenable: lang,
    builder: (_, code, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      builder: (_, child) => Directionality(
          textDirection: code == 'ur' ? TextDirection.rtl : TextDirection.ltr,
          child: child!),
      home: Shell(key: ValueKey(code)),
    ),
  ));
}

String clock(BuildContext c, int m) =>
    TimeOfDay(hour: m ~/ 60, minute: m % 60).format(c);

bool inside(Rule r, int now) {
  final int s = r['start'], e = r['end'];
  var day = DateTime.now().weekday;
  if (s > e && now < e) day = day == 1 ? 7 : day - 1;
  final List days = r['days'] ?? [1, 2, 3, 4, 5, 6, 7];
  return days.contains(day) &&
      (s <= e ? now >= s && now < e : now >= s || now < e);
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Rule> rules = [];
  Timer? tick;
  int busy = 0;

  @override
  void initState() {
    super.initState();
    load();
    tick = Timer.periodic(Duration(seconds: 15), (_) => setState(() {}));
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final raw = await calls.invokeMethod<String>('get', 'rules') ?? '[]';
    busy = int.tryParse(
            await calls.invokeMethod<String>('get', 'busyUntil') ?? '') ??
        0;
    if (mounted) setState(() => rules = List<Rule>.from(jsonDecode(raw)));
  }

  Future<void> save() async {
    setState(() {});
    await calls.invokeMethod('set', ['rules', jsonEncode(rules)]);
  }

  Future<void> edit([Rule? old]) async {
    final result = await showModalBottomSheet<Rule>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => Editor(old),
    );
    if (result == null) return;
    final i = old == null ? -1 : rules.indexOf(old);
    i < 0 ? rules.add(result) : rules[i] = result;
    await save();
  }

  Future<void> setBusy(int minutes) async {
    setState(() => busy = minutes == 0
        ? 0
        : DateTime.now()
            .add(Duration(minutes: minutes))
            .millisecondsSinceEpoch);
    await calls.invokeMethod('set', ['busyUntil', '$busy']);
  }

  void remove(int i) {
    final r = rules.removeAt(i);
    save();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr('Routine deleted')),
      action: SnackBarAction(
          label: tr('Undo'),
          onPressed: () {
            rules.insert(i.clamp(0, rules.length), r);
            save();
          }),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final n = TimeOfDay.now();
    final now = n.hour * 60 + n.minute;
    final until = DateTime.fromMillisecondsSinceEpoch(busy);
    final isBusy = until.isAfter(DateTime.now());
    final active = isBusy
        ? <String, dynamic>{
            'name': 'Busy mode',
            'end': until.hour * 60 + until.minute
          }
        : rules.where((r) => r['on'] == true && inside(r, now)).firstOrNull;
    Theme.of(context).colorScheme;
    Theme.of(context).textTheme;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
          onPressed: edit,
          icon: Icon(Icons.add),
          label: Text(tr('New routine'))),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: hero(active)),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 20, 16, 96),
          sliver: SliverList.list(children: [
            if (isBusy)
              FilledButton(
                  onPressed: () => setBusy(0),
                  child: Text(tr('Turn off busy mode')))
            else
              Row(children: [
                for (final (label, m) in [
                  ('Busy 30 min', 30),
                  ('Busy 1 hour', 60),
                  ('Busy 2 hours', 120)
                ])
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 3),
                      child: Button3D(label: tr(label), onTap: () => setBusy(m)),
                    ),
                  ),
              ]),
            SizedBox(height: 20),
            if (rules.isEmpty)
              Padding(
                padding: EdgeInsets.all(32),
                child: Text(tr('Tap New routine to set your first schedule'),
                    textAlign: TextAlign.center),
              ),
            for (var i = 0; i < rules.length; i++) Appear(index: i, child: card(i, now)),
          ]),
        ),
      ]),
    );
  }

  String nextText() {
    final now = DateTime.now();
    Rule? best;
    DateTime? at;
    for (final r in rules.where((r) => r['on'] == true)) {
      final List days = r['days'] ?? [1, 2, 3, 4, 5, 6, 7];
      for (var d = 0; d <= 7; d++) {
        final t = DateTime(now.year, now.month, now.day + d, r['start'] ~/ 60,
            r['start'] % 60);
        if (!t.isAfter(now) || !days.contains(t.weekday)) continue;
        if (at == null || t.isBefore(at)) {
          best = r;
          at = t;
        }
        break;
      }
    }
    if (best == null || at == null) return tr('No upcoming routine');
    final day = at.day == now.day ? '' : '${tr(dayNames[at.weekday - 1])} ';
    return '${tr('Next:')} ${best['name']}, $day${clock(context, best['start'])}';
  }

  Widget hero(Rule? active) {
    final on = active != null;
    return Container(
      padding: EdgeInsets.fromLTRB(
          24, MediaQuery.paddingOf(context).top + 20, 24, 28),
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF26337F), ink, teal]),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
          boxShadow: [
            BoxShadow(
                color: Colors.black26, blurRadius: 18, offset: Offset(0, 8))
          ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(tr('Call Assistant'),
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w600))),
          TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: Icon(Icons.translate),
              label: Text(lang.value == 'ur' ? 'English' : 'اردو'),
              onPressed: () async {
                lang.value = lang.value == 'ur' ? 'en' : 'ur';
                await calls.invokeMethod('set', ['lang', lang.value]);
              }),
        ]),
        SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
        Text(on ? '${tr(active['name'])} ${tr('is on')}' : tr('Calls are normal'),
            style: TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w700)),
        SizedBox(height: 4),
        Text(
            on
                ? '${tr('Declining calls until')} ${clock(context, active['end'])}'
                : nextText(),
            style: TextStyle(color: Colors.white70, fontSize: 15)),
                ]),
          ),
          Emblem(active: on),
        ]),
      ]),
    );
  }

  Widget card(int i, int now) {
    final r = rules[i];
    final on = r['on'] == true;
    final accent = colorFor(r['name']);
    final s = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => edit(r),
        child: Padding(
          padding: EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                  backgroundColor: on ? accent : s.outline,
                  foregroundColor: Colors.white,
                  child: Icon(iconFor(r['name']))),
              SizedBox(width: 12),
              Expanded(child: Text(r['name'], style: t.titleMedium)),
              Switch(
                  value: on,
                  activeTrackColor: accent,
                  onChanged: (v) {
                    r['on'] = v;
                    save();
                  }),
            ]),
            Text(
                '${clock(context, r['start'])} – ${clock(context, r['end'])}',
                style: t.headlineSmall
                    ?.copyWith(
                    color: on ? accent : s.outline,
                    fontWeight: FontWeight.w600)),
            Text((r['days'] == null || r['days'].length == 7)
                ? tr('Every day')
                : [for (final d in r['days']) tr(dayNames[d - 1])].join(', ')),
            SizedBox(height: 12),
            SizedBox(
              height: 10,
              width: double.infinity,
              child: CustomPaint(
                  painter: DayBar(r['start'], r['end'], now,
                      on ? accent : s.outline, s.surfaceDim, s.onSurface)),
            ),
            SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: Text(r['sms'] ?? '',
                      maxLines: 2, overflow: TextOverflow.ellipsis)),
              IconButton(
                  tooltip: tr('Delete'),
                  onPressed: () => remove(i),
                  icon: Icon(Icons.delete_outline)),
            ]),
          ]),
        ),
      ),
    );
  }
}

const templates = [
  ('Sleep', 23 * 60, 7 * 60, 'I’m sleeping right now. I’ll call you in the morning.'),
  ('Work', 9 * 60, 17 * 60, 'I’m at work. I’ll call you back later.'),
  ('Prayer', 13 * 60, 13 * 60 + 30, 'I’m at prayer. I’ll call you back shortly.'),
  ('Study', 19 * 60, 21 * 60, 'I’m studying. Let’s talk later.'),
];

IconData iconFor(String name) {
  final n = name.toLowerCase();
  if (n.contains('sleep') || n.contains('نیند') || n.contains('son')) return Icons.bedtime_outlined;
  if (n.contains('work') || n.contains('کام') || n.contains('kaam') || n.contains('office')) return Icons.work_outline;
  if (n.contains('pray') || n.contains('نماز') || n.contains('namaz')) return Icons.mosque_outlined;
  if (n.contains('study') || n.contains('پڑھ') || n.contains('parh') || n.contains('class')) return Icons.school_outlined;
  return Icons.schedule;
}

/// 24 ghante ki patti: routine ka waqt aur abhi ka nishaan
class DayBar extends CustomPainter {
  DayBar(this.start, this.end, this.now, this.fill, this.track, this.marker);
  final int start, end, now;
  final Color fill, track, marker;

  @override
  void paint(Canvas c, Size z) {
    double x(int m) => z.width * m / 1440;
    void bar(int a, int b, Color col) => c.drawRect(
        Rect.fromLTRB(x(a), 0, x(b), z.height), Paint()..color = col);
    c.clipRRect(
        RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(5)));
    bar(0, 1440, track);
    if (start <= end) {
      bar(start, end, fill);
    } else {
      bar(start, 1440, fill);
      bar(0, end, fill);
    }
    c.drawRect(Rect.fromLTWH(x(now) - 1.5, 0, 3, z.height),
        Paint()..color = marker);
  }

  @override
  bool shouldRepaint(DayBar o) => true;
}

class Editor extends StatefulWidget {
  const Editor(this.rule, {super.key});
  final Rule? rule;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final name = TextEditingController(text: widget.rule?['name'] ?? '');
  late final sms = TextEditingController(
      text: widget.rule?['sms'] ??
          tr('I’m busy right now. Please call later.'));
  late int start = widget.rule?['start'] ?? 23 * 60;
  late int end = widget.rule?['end'] ?? 7 * 60;
  String? error;
  late final days = Set<int>.from(widget.rule?['days'] ?? [1, 2, 3, 4, 5, 6, 7]);

  @override
  void dispose() {
    name.dispose();
    sms.dispose();
    super.dispose();
  }

  Widget timeButton(String label, int value, ValueChanged<int> set) => Expanded(
        child: OutlinedButton(
          onPressed: () async {
            final v = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60));
            if (v != null && mounted) setState(() => set(v.hour * 60 + v.minute));
          },
          child: Padding(
            padding: EdgeInsets.all(10),
            child: Text('$label\n${clock(context, value)}',
                textAlign: TextAlign.center),
          ),
        ),
      );

  void submit() {
    if (name.text.trim().isEmpty || sms.text.trim().isEmpty) {
      setState(() => error = tr('Enter both a name and a message'));
    } else if (days.isEmpty) {
      setState(() => error = tr('Select at least one day'));
    } else if (start == end) {
      setState(() => error = tr('Start and end times must differ'));
    } else {
      Navigator.pop<Rule>(context, {
        'id': widget.rule?['id'] ?? DateTime.now().millisecondsSinceEpoch,
        'name': name.text.trim(),
        'sms': sms.text.trim(),
        'start': start,
        'end': end,
        'days': days.toList()..sort(),
        'on': widget.rule?['on'] ?? true,
      });
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.rule == null) ...[
            Wrap(spacing: 8, children: [
              for (final (label, from, to, message) in templates)
                ActionChip(
                    avatar:
                        Icon(iconFor(label), size: 18, color: colorFor(label)),
                    label: Text(tr(label)),
                    onPressed: () => setState(() {
                          name.text = tr(label);
                          sms.text = tr(message);
                          start = from;
                          end = to;
                        })),
            ]),
            SizedBox(height: 16),
          ],
          TextField(
              controller: name,
              decoration: InputDecoration(labelText: tr('Routine name'))),
          SizedBox(height: 12),
          Row(children: [
            timeButton(tr('From'), start, (v) => start = v),
            SizedBox(width: 12),
            timeButton(tr('To'), end, (v) => end = v),
          ]),
          SizedBox(height: 12),
          Wrap(spacing: 6, children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                  label: Text(tr(dayNames[d - 1])),
                  selected: days.contains(d),
                  onSelected: (v) =>
                      setState(() => v ? days.add(d) : days.remove(d))),
          ]),
          SizedBox(height: 12),
          TextField(
              controller: sms,
              maxLines: 3,
              decoration: InputDecoration(labelText: tr('SMS message'))),
          if (error != null)
            Text(error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          SizedBox(height: 16),
          FilledButton(onPressed: submit, child: Text(tr('Save routine'))),
        ]),
      );
}
