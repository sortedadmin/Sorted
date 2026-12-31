import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'extras.dart';
import 'locations.dart';
import 'state.dart';

const green = Color(0xFF1CE783);

ThemeData theme(Brightness b) {
  final dark = b == Brightness.dark;
  final bg = dark ? const Color(0xFF0B0C0F) : const Color(0xFFF6F6F8);
  final card = dark ? const Color(0xFF18181B) : Colors.white;
  final line = dark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7);
  final accent = dark ? green : const Color(0xFF047857);
  final scheme = ColorScheme.fromSeed(seedColor: green, brightness: b).copyWith(
    primary: accent,
    onPrimary: dark ? Colors.black : Colors.white,
    surface: bg,
    onSurface: dark ? const Color(0xFFF4F4F5) : const Color(0xFF18181B),
    onSurfaceVariant: dark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B),
    outlineVariant: line,
    surfaceContainer: card,
    surfaceContainerHigh: card,
    surfaceContainerHighest: dark ? const Color(0xFF27272A) : const Color(0xFFECECEF),
    secondaryContainer: green.withValues(alpha: 0.22),
  );
  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(backgroundColor: bg, surfaceTintColor: Colors.transparent),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: line)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
      border: border(line),
      enabledBorder: border(line),
      focusedBorder: border(accent),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.black,
        minimumSize: const Size(64, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Rebuilds whenever the app data changes.
class Live extends StatelessWidget {
  const Live(this.app, this.builder, {super.key});
  final AppState app;
  final Widget Function(BuildContext) builder;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (c, _) => builder(c));
}

void push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

Color muted(BuildContext c) => Theme.of(c).colorScheme.onSurfaceVariant;
Color accent(BuildContext c) => Theme.of(c).colorScheme.primary;

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 22});
  final double size;
  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(text: 'SOR', style: TextStyle(color: accent(context))),
          const TextSpan(text: 'TED'),
        ]),
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w900),
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.padding = 14, this.highlighted = false});
  final Widget child;
  final VoidCallback? onTap;
  final double padding;
  final bool highlighted;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        shape: highlighted
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: accent(context), width: 2))
            : null,
        child: InkWell(onTap: onTap, child: Padding(padding: EdgeInsets.all(padding), child: SizedBox(width: double.infinity, child: child))),
      );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
          if (trailing != null) trailing!,
        ]),
      );
}

class Empty extends StatelessWidget {
  const Empty(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
        child: Column(children: [
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: muted(context), fontWeight: FontWeight.w600)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

class Line extends StatelessWidget {
  const Line(this.left, this.right, {super.key, this.bold = false});
  final String left, right;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // A long label wraps instead of pushing the value off the screen.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.5),
            child: Text(left, style: TextStyle(color: bold ? null : muted(context), fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(right, textAlign: TextAlign.right, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w700))),
        ]),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final c = switch (status) {
      'Pending' || 'Requested' => dark ? Colors.amber : const Color(0xFF92400E),
      'Preparing' || 'Accepted' => dark ? Colors.lightBlueAccent : const Color(0xFF1D4ED8),
      'Ready for Pickup' || 'Scheduled' || 'Out for Delivery' => dark ? const Color(0xFFA5B4FC) : const Color(0xFF4338CA),
      'Cancelled' || 'Closed' => dark ? const Color(0xFFFB7185) : const Color(0xFFBE123C),
      _ => accent(context),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Text(status, style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

/// A photo from the server, with an emoji when there is none.
class Photo extends StatelessWidget {
  const Photo(this.url, {super.key, this.emoji = '📦', this.width, this.height, this.fit = BoxFit.cover, this.radius = 12});
  final String? url;
  final String emoji;
  final double? width, height;
  final BoxFit fit;
  final double radius;
  @override
  Widget build(BuildContext context) {
    Widget fallback() => Center(child: Text(emoji, style: TextStyle(fontSize: (width ?? height ?? 120) * 0.45)));
    final ok = url != null && url!.startsWith('http');
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: width,
        height: height,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: ok ? Image.network(url!, fit: fit, errorBuilder: (_, __, ___) => fallback()) : fallback(),
      ),
    );
  }
}

List<String> photosOf(Rec item) => [for (final p in (item['photos'] as List? ?? [])) '$p'];
String? firstPhoto(Rec item) => photosOf(item).isEmpty ? null : photosOf(item).first;
String itemEmoji(Rec item) => '${item['emoji'] ?? '📦'}';

void viewPhoto(BuildContext context, String url) => push(
      context,
      Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Center(child: InteractiveViewer(child: Image.network(url, errorBuilder: (_, __, ___) => const SizedBox()))),
      ),
    );

Future<bool> confirm(BuildContext context, String text, {String yes = 'Yes'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;

/// A long list with a search box, used for states and districts.
class PlaceField extends StatelessWidget {
  const PlaceField(this.label, this.value, this.options, this.onPick, {super.key});
  final String label, value;
  final List<String> options;
  final void Function(String) onPick;

  Future<void> open(BuildContext context) async {
    var q = '';
    final picked = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final list = options.where((x) => x.toLowerCase().contains(q)).toList();
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              TextField(decoration: InputDecoration(hintText: 'Search $label', prefixIcon: const Icon(Icons.search)), onChanged: (v) => set(() => q = v.trim().toLowerCase())),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => ListTile(title: Text(list[i]), selected: list[i] == value, onTap: () => Navigator.pop(c, list[i])),
                ),
              ),
            ]),
          ),
        );
      }),
    );
    if (picked != null) onPick(picked);
  }

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => open(context),
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.arrow_drop_down)),
          child: Text(value.isEmpty ? 'Select' : value, overflow: TextOverflow.ellipsis),
        ),
      );
}

Future<void> pickLocation(BuildContext context, AppState app) async {
  var s = india.containsKey(app.region) ? app.region : 'Odisha';
  var d = india[s]!.contains(app.district) ? app.district : india[s]!.first;
  final l = TextEditingController(text: app.locality);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(c).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Heading('Choose your location'),
            PlaceField('State', s, india.keys.toList(), (v) => set(() {
                  s = v;
                  d = india[v]!.first;
                  l.clear();
                })),
            const SizedBox(height: 12),
            PlaceField('District', d, india[s]!, (v) => set(() {
                  d = v;
                  l.clear();
                })),
            const SizedBox(height: 12),
            TextField(controller: l, decoration: const InputDecoration(labelText: 'Town or locality (optional)')),
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              if (s == 'Odisha')
                for (final x in localities[d] ?? const <String>[]) ActionChip(label: Text(x), onPressed: () => set(() => l.text = x)),
            ]),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                app.setLocation(s, d, l.text);
                Navigator.pop(c);
              },
              child: const Text('Apply'),
            ),
          ]),
        ),
      ),
    ),
  );
}

Future<void> shareShop(Rec b) async {
  final url = 'https://sortedindia.pages.dev/?business=${b['id']}';
  final text = '${b['name']} 🛍️\n${b['type'] == 'services' ? 'Book' : 'Order'} online on SORTED:\n$url';
  // Some apps drop the caption, so the link is also copied ready to paste.
  Clipboard.setData(ClipboardData(text: url));
  XFile? cover;
  if ('${b['cover_image']}'.startsWith('http')) {
    try {
      final r = await http.get(Uri.parse('${b['cover_image']}')).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) throw Exception('cover ${r.statusCode}');
      final type = r.headers['content-type'] ?? 'image/jpeg';
      final ext = type.contains('png') ? 'png' : (type.contains('webp') ? 'webp' : 'jpg');
      final file = File('${Directory.systemTemp.path}/shop-cover.$ext');
      await file.writeAsBytes(r.bodyBytes, flush: true);
      cover = XFile(file.path, mimeType: type);
    } catch (e) {
      debugPrint('share: $e');
      toast('Could not load the cover photo, sharing the link only', error: true);
    }
  }
  await SharePlus.instance.share(cover == null ? ShareParams(text: text) : ShareParams(text: text, files: [cover]));
}

void showNotifications(BuildContext context, AppState app) => push(context, NotificationsPage(app));

class NotificationsPage extends StatelessWidget {
  const NotificationsPage(this.app, {super.key});
  final AppState app;
  @override
  Widget build(BuildContext context) => Live(
      app,
      (c) => Scaffold(
            appBar: AppBar(title: const Text('Notifications'), actions: [
              if (app.notifications.isNotEmpty)
                TextButton(onPressed: () => app.run(app.api.clearNotifications), child: const Text('Clear all')),
            ]),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              if (app.notifications.isEmpty) const Empty('No notifications yet.'),
              for (final n in app.notifications)
                Panel(
                  highlighted: n['read'] != true,
                  onTap: () => app.openNotification(n),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${n['title']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('${n['message']}', style: TextStyle(color: muted(c))),
                  ]),
                ),
            ]),
          ));
}

class Bell extends StatelessWidget {
  const Bell(this.app, {super.key});
  final AppState app;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Notifications',
        onPressed: () => showNotifications(context, app),
        icon: Badge(isLabelVisible: app.unread > 0, label: Text('${app.unread}'), child: const Icon(Icons.notifications_none)),
      );
}

/// Profile header, account details, appearance and log out: shared by both roles.
class AccountSection extends StatelessWidget {
  const AccountSection(this.app, this.role, {super.key, this.extra = const []});
  final AppState app;
  final String role;
  final List<Widget> extra;
  @override
  Widget build(BuildContext context) {
    final me = app.me!;
    final name = '${me['name'] ?? ''}';
    return ListView(padding: const EdgeInsets.all(16), children: [
      Panel(
        child: Row(children: [
          CircleAvatar(radius: 28, child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              Text('${me['email']}', style: TextStyle(color: muted(context))),
              Text(role, style: TextStyle(color: accent(context), fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
      ),
      ...extra,
      Panel(child: Column(children: [Line('Name', name), Line('Email', '${me['email']}'), Line('Mobile', '${me['mobile'] ?? '—'}')])),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => editProfile(context, app), child: const Text('Edit profile'))),
        const SizedBox(width: 10),
        Expanded(child: OutlinedButton(onPressed: () => changePassword(context, app), child: const Text('Password'))),
      ]),
      const SizedBox(height: 12),
      Panel(
        padding: 0,
        child: ExpansionTile(
          shape: const Border(),
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Settings'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.dark, label: Text('🌙 Dark')),
                ButtonSegment(value: ThemeMode.light, label: Text('☀️ Light')),
              ],
              selected: {app.themeMode},
              onSelectionChanged: (s) => app.setTheme(s.first),
            ),
          ],
        ),
      ),
      TextButton(onPressed: app.logout, child: const Text('Log Out', style: TextStyle(color: Color(0xFFF43F5E), fontWeight: FontWeight.w800))),
    ]);
  }
}

/// Asks why, then sends a report to the SORTED team.
Future<void> report(BuildContext context, AppState app, String title, String rpc, Rec params) async {
  final text = TextEditingController();
  final reason = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(controller: text, maxLines: 3, maxLength: 300, decoration: const InputDecoration(labelText: 'What is wrong?')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, text.text.trim()), child: const Text('Send')),
      ],
    ),
  );
  if (reason == null) return;
  if (reason.isEmpty) return toast('Please say what is wrong.', error: true);
  await app.run(() async => app.api.rpc(rpc, {...params, 'p_reason': reason}), 'Report sent. Thank you.');
}

/// Tells a seller why buyers cannot see their shop.
class ApprovalBanner extends StatelessWidget {
  const ApprovalBanner(this.b, {super.key});
  final Rec b;
  @override
  Widget build(BuildContext context) {
    final state = approvalOf(b);
    if (state == 'approved') return const SizedBox.shrink();
    final note = '${b['review_note'] ?? ''}';
    final (title, help) = switch (state) {
      'rejected' => ('❌ Not approved', 'Fix the problem and edit the shop to send it again.'),
      'suspended' => ('⛔ Suspended', 'Buyers cannot see this shop. Contact SORTED support.'),
      _ => ('⏳ Waiting for approval', 'Buyers will see this shop once it is approved.'),
    };
    return Panel(
      highlighted: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$title · ${b['name']}', style: const TextStyle(fontWeight: FontWeight.w900)),
        if (note.isNotEmpty) Text('Reason: $note'),
        Text(help, style: TextStyle(color: muted(context), fontSize: 12)),
      ]),
    );
  }
}
