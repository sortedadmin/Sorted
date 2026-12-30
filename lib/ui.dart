import 'package:flutter/material.dart';

import 'state.dart';

const green = Color(0xFF1CE783);
const amber = Color(0xFFFBBF24);
const rose = Color(0xFFF43F5E);

ThemeData theme() {
  const card = Color(0xFF18181B), line = Color(0xFF27272A), bg = Color(0xFF0B0C0F);
  final scheme = ColorScheme.fromSeed(seedColor: green, brightness: Brightness.dark).copyWith(
    primary: green,
    onPrimary: Colors.black,
    surface: bg,
    surfaceContainer: card,
    surfaceContainerHigh: card,
    outlineVariant: line,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: const AppBarTheme(backgroundColor: bg, surfaceTintColor: Colors.transparent),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: line)),
    ),
    inputDecorationTheme: InputDecorationTheme(filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class Live extends StatelessWidget {
  const Live(this.app, this.builder, {super.key});
  final AdminState app;
  final Widget Function(BuildContext) builder;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (c, _) => builder(c));
}

void push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

Color muted(BuildContext c) => Theme.of(c).colorScheme.onSurfaceVariant;

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(14), child: SizedBox(width: double.infinity, child: child))),
      );
}

class Empty extends StatelessWidget {
  const Empty(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: muted(context)))));
}

class Info extends StatelessWidget {
  const Info(this.label, this.value, {super.key});
  final String label;
  final Object? value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 92, child: Text(label, style: TextStyle(color: muted(context)))),
          Expanded(child: Text('${value ?? ''}'.isEmpty ? '—' : '${value ?? '—'}')),
        ]),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final color = switch (text) {
      'approved' || 'Completed' || 'Delivered' || 'Picked Up' => green,
      'pending' || 'Pending' || 'Requested' || 'open' => amber,
      'rejected' || 'suspended' || 'Cancelled' || 'blocked' => rose,
      _ => Colors.blueAccent,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

class Cover extends StatelessWidget {
  const Cover(this.url, {super.key});
  final Object? url;
  @override
  Widget build(BuildContext context) {
    const none = SizedBox(height: 90, child: Center(child: Text('No photo')));
    if (!'$url'.startsWith('http')) return none;
    return InkWell(
      onTap: () => showDialog<void>(context: context, builder: (c) => Dialog(child: InteractiveViewer(child: Image.network('$url')))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network('$url', cacheHeight: (180 * MediaQuery.devicePixelRatioOf(context)).round(), height: 180, width: double.infinity, fit: BoxFit.contain, errorBuilder: (_, __, ___) => none),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, String text, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(content: Text(text), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
      ]),
    ) ==
    true;

/// Returns null when cancelled or left empty.
Future<String?> ask(BuildContext context, String title, String label) async {
  final text = TextEditingController();
  final v = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(controller: text, maxLength: 300, maxLines: 3, minLines: 1, decoration: InputDecoration(labelText: label)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, text.text.trim()), child: const Text('OK')),
      ],
    ),
  );
  return (v == null || v.isEmpty) ? null : v;
}

class Saving extends StatelessWidget {
  const Saving({super.key});
  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 48, child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3))));
}
