import 'package:flutter/material.dart';

import 'api.dart';
import 'locations.dart';
import 'shops.dart';
import 'state.dart';
import 'ui.dart';

class OrdersTab extends StatefulWidget {
  const OrdersTab(this.app, {super.key});
  final AdminState app;
  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  String q = '', kind = 'order';

  @override
  Widget build(BuildContext context) {
    final list = widget.app.orders
        .where((o) => o['kind'] == kind)
        .where((o) => q.isEmpty || '${o['business_name']} ${o['customer_name']} ${o['customer_phone']} ${o['id']}'.toLowerCase().contains(q))
        .toList();
    return RefreshIndicator(
      onRefresh: widget.app.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'order', label: Text('Orders')), ButtonSegment(value: 'booking', label: Text('Bookings'))],
          selected: {kind},
          onSelectionChanged: (s) => setState(() => kind = s.first),
        ),
        const SizedBox(height: 10),
        TextField(decoration: const InputDecoration(labelText: 'Search shop, buyer or phone'), onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
        const SizedBox(height: 10),
        if (list.isEmpty) const Empty('Nothing found.'),
        for (final o in list) OrderCard(o, key: ValueKey(o['id'])),
      ]),
    );
  }
}

class OrderCard extends StatelessWidget {
  const OrderCard(this.o, {super.key});
  final Rec o;
  @override
  Widget build(BuildContext context) {
    final booking = o['kind'] == 'booking';
    final to = o['delivery_address'] is Map ? o['delivery_address'] as Map : null;
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        title: Text('${o['business_name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${o['customer_name']} · ${money(booking ? o['price'] : o['total'])}\n${when(o['created_at'])}'),
        trailing: Pill('${o['status']}'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Info('Buyer phone', o['customer_phone']),
          Info('Email', o['customer_email']),
          if (booking) ...[
            Info('Service', o['service_name']),
            Info('Slot', '${o['date']} ${o['time']}'),
            Info('Address', o['address']),
          ] else ...[
            for (final i in (o['items'] as List? ?? const []).cast<Map<dynamic, dynamic>>())
              Info('${i['qty']} ×', '${i['name']} · ${money(i['price'])}'),
            Info('Type', o['fulfillment']),
            if (to != null && o['fulfillment'] == 'delivery') Info('Deliver to', '${to['address']} · ${to['phone']}'),
          ],
        ],
      ),
    );
  }
}

class MoreTab extends StatelessWidget {
  const MoreTab(this.app, {super.key});
  final AdminState app;
  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String label, Widget Function() page, [int badge = 0]) => Card(
          child: ListTile(
            leading: Icon(icon),
            title: Text(label),
            trailing: badge > 0 ? Badge(label: Text('$badge')) : const Icon(Icons.chevron_right),
            onTap: () => push(context, page()),
          ),
        );
    return ListView(padding: const EdgeInsets.all(16), children: [
      row(Icons.people_outline, 'Users', () => UsersPage(app)),
      row(Icons.flag_outlined, 'Reports', () => ReportsPage(app), app.openReports),
      row(Icons.star_outline, 'Reviews', () => ReviewsPage(app)),
      row(Icons.campaign_outlined, 'Announcement', () => AnnouncePage(app)),
      row(Icons.category_outlined, 'Categories', () => CategoriesPage(app)),
      row(Icons.bar_chart, 'Sales by district', () => SalesPage(app)),
      TextButton(onPressed: app.logout, child: const Text('Log Out', style: TextStyle(color: rose))),
    ]);
  }
}

Future<void> setBlocked(BuildContext context, AdminState app, Object? id, String name, bool on) async {
  if (on && !await confirm(context, 'Block $name? They cannot order or sell, and any shops of theirs are suspended.', 'Block')) return;
  await app.run(() async => app.api.rpc('admin_block', {'p_user': id, 'p_on': on}), on ? '$name blocked' : '$name unblocked');
}

class UsersPage extends StatefulWidget {
  const UsersPage(this.app, {super.key});
  final AdminState app;
  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  String q = '', role = 'all';
  @override
  Widget build(BuildContext context) => Live(widget.app, (context) {
        final app = widget.app;
        final list = app.users
            .where((u) => role == 'all' || u['role'] == role)
            .where((u) => q.isEmpty || '${u['name']} ${u['email']} ${u['mobile']}'.toLowerCase().contains(q))
            .toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Users')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            TextField(decoration: const InputDecoration(labelText: 'Search name, email or mobile'), onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
            const SizedBox(height: 10),
            Wrap(spacing: 6, children: [
              for (final (value, label) in [('all', 'All'), ('customer', 'Buyers'), ('owner', 'Sellers')])
                ChoiceChip(label: Text(label), selected: role == value, onSelected: (_) => setState(() => role = value)),
            ]),
            const SizedBox(height: 10),
            if (list.isEmpty) const Empty('No users found.'),
            for (final u in list)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${u['name']}', style: const TextStyle(fontWeight: FontWeight.w800))),
                    if (u['blocked'] == true) const Pill('blocked'),
                  ]),
                  Text('${u['role'] == 'owner' ? 'Seller' : 'Buyer'} · ${u['mobile'] ?? '—'}\n${u['email']}', style: TextStyle(color: muted(context))),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setBlocked(context, app, u['id'], '${u['name']}', u['blocked'] != true),
                      child: Text(u['blocked'] == true ? 'Unblock' : 'Block', style: TextStyle(color: u['blocked'] == true ? green : rose)),
                    ),
                  ),
                ]),
              ),
          ]),
        );
      });
}

class ReportsPage extends StatelessWidget {
  const ReportsPage(this.app, {super.key});
  final AdminState app;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        return Scaffold(
          appBar: AppBar(title: const Text('Reports')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (app.reports.isEmpty) const Empty('No reports.'),
            for (final r in app.reports)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(r['user_id'] != null ? 'Buyer: ${r['reported_user']}' : 'Shop: ${r['shop'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Pill('${r['status']}'),
                  ]),
                  const SizedBox(height: 6),
                  Text('${r['reason']}'),
                  Text('By ${r['reporter']} (${r['reporter_mobile'] ?? '—'}) · ${when(r['created_at'])}', style: TextStyle(color: muted(context), fontSize: 12)),
                  Wrap(spacing: 8, children: [
                    if (r['user_id'] == null && r['business_id'] != null)
                      TextButton(onPressed: () => push(context, ShopDetail(app, '${r['business_id']}')), child: const Text('View shop')),
                    if (r['user_id'] != null && !app.isBlocked('${r['user_id']}'))
                      TextButton(
                        onPressed: () => setBlocked(context, app, r['user_id'], '${r['reported_user']}', true),
                        child: const Text('Block buyer', style: TextStyle(color: rose)),
                      ),
                    if (r['status'] == 'open')
                      TextButton(onPressed: () => app.run(() async => app.api.rpc('admin_close_report', {'p_id': r['id']}), 'Report closed'), child: const Text('Close')),
                  ]),
                ]),
              ),
          ]),
        );
      });
}

class ReviewsPage extends StatelessWidget {
  const ReviewsPage(this.app, {super.key});
  final AdminState app;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        return Scaffold(
          appBar: AppBar(title: const Text('Reviews')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (app.reviews.isEmpty) const Empty('No reviews yet.'),
            for (final r in app.reviews)
              Panel(
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r['shop']}${r['item'] != null ? ' · ${r['item']}' : ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('★ ${r['rating']}  ${r['customer_name']}', style: TextStyle(color: muted(context))),
                      Text('${r['comment'] ?? ''}'),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Remove review',
                    icon: const Icon(Icons.delete_outline, color: rose),
                    onPressed: () async {
                      if (!await confirm(context, 'Remove this review?', 'Remove')) return;
                      await app.run(() async => app.api.rpc('admin_delete_review', {'p_id': '${r['id']}'}), 'Review removed');
                    },
                  ),
                ]),
              ),
          ]),
        );
      });
}

class AnnouncePage extends StatefulWidget {
  const AnnouncePage(this.app, {super.key});
  final AdminState app;
  @override
  State<AnnouncePage> createState() => _AnnouncePageState();
}

class _AnnouncePageState extends State<AnnouncePage> {
  final title = TextEditingController(), message = TextEditingController();
  String audience = 'all';
  String? region, district;
  bool busy = false;

  Future<void> send() async {
    final app = widget.app;
    if (title.text.trim().isEmpty || message.text.trim().isEmpty) return toast('Write a title and a message.', error: true);
    final who = {'all': 'everyone', 'buyers': 'buyers', 'sellers': 'sellers'}[audience];
    final where = district ?? region ?? 'all of India';
    if (!await confirm(context, 'Send to $who in $where?', 'Send')) return;
    setState(() => busy = true);
    try {
      final n = await app.api.rpc('admin_announce', {
        'p_title': title.text.trim(),
        'p_message': message.text.trim(),
        'p_audience': audience,
        'p_state': region,
        'p_district': district,
      });
      toast('Sent to $n ${n == 1 ? 'person' : 'people'}');
      title.clear();
      message.clear();
    } catch (e) {
      toast(friendlyError(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Widget pick(String label, String? value, List<String> options, void Function(String?) set) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String?>(
          key: ValueKey('$label$region'),
          value: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('All')),
            for (final o in options) DropdownMenuItem<String?>(value: o, child: Text(o)),
          ],
          onChanged: (v) => setState(() => set(v)),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Announcement')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'all', label: Text('Everyone')),
              ButtonSegment(value: 'buyers', label: Text('Buyers')),
              ButtonSegment(value: 'sellers', label: Text('Sellers')),
            ],
            selected: {audience},
            onSelectionChanged: (s) => setState(() => audience = s.first),
          ),
          const SizedBox(height: 12),
          pick('State', region, india.keys.toList(), (v) {
            region = v;
            district = null;
          }),
          if (region != null) pick('District', district, india[region]!, (v) => district = v),
          TextField(controller: title, maxLength: 80, decoration: const InputDecoration(labelText: 'Title')),
          TextField(controller: message, maxLength: 300, minLines: 3, maxLines: 6, decoration: const InputDecoration(labelText: 'Message')),
          const SizedBox(height: 12),
          FilledButton(onPressed: busy ? null : send, child: Text(busy ? 'Sending…' : 'Send')),
        ]),
      );
}

class CategoriesPage extends StatefulWidget {
  const CategoriesPage(this.app, {super.key});
  final AdminState app;
  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  String type = 'products';
  @override
  Widget build(BuildContext context) => Live(widget.app, (context) {
        final app = widget.app;
        final list = app.categories.where((c) => c['type'] == type).toList();
        Future<void> change(String name, bool add) => app.run(
            () async => app.api.rpc('admin_category', {'p_type': type, 'p_name': name, 'p_add': add}), add ? 'Category added' : 'Category removed');
        return Scaffold(
          appBar: AppBar(title: const Text('Categories')),
          floatingActionButton: FloatingActionButton(
            onPressed: () async {
              final name = await ask(context, 'New category', 'Name');
              if (name != null) await change(name, true);
            },
            child: const Icon(Icons.add),
          ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'products', label: Text('Products')), ButtonSegment(value: 'services', label: Text('Services'))],
              selected: {type},
              onSelectionChanged: (s) => setState(() => type = s.first),
            ),
            const SizedBox(height: 8),
            Text('The built-in categories in SORTED are always offered. These are the added ones.', style: TextStyle(color: muted(context), fontSize: 12)),
            if (list.isEmpty) const Empty('No categories added.'),
            for (final c in list)
              Card(
                child: ListTile(
                  title: Text('${c['name']}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: rose),
                    onPressed: () async {
                      if (await confirm(context, 'Remove ${c['name']}?', 'Remove')) await change('${c['name']}', false);
                    },
                  ),
                ),
              ),
          ]),
        );
      });
}

class SalesPage extends StatelessWidget {
  const SalesPage(this.app, {super.key});
  final AdminState app;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final byDistrict = <String, (double, int)>{};
        final byDay = <String, double>{};
        for (final s in app.sales) {
          final key = '${s['district']}, ${s['state']}';
          final old = byDistrict[key] ?? (0.0, 0);
          byDistrict[key] = (old.$1 + num0(s['amount']), old.$2 + num0(s['count']).toInt());
          byDay['${s['day']}'] = (byDay['${s['day']}'] ?? 0) + num0(s['amount']);
        }
        final districts = byDistrict.entries.toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));
        final now = DateTime.now();
        final days = [for (var i = 29; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
        double of(DateTime d) => byDay['${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'] ?? 0;
        final total = districts.fold(0.0, (a, e) => a + e.value.$1);
        final topDay = days.map(of).fold(1.0, (a, b) => b > a ? b : a);
        final topDistrict = districts.isEmpty ? 1.0 : districts.first.value.$1;
        return Scaffold(
          appBar: AppBar(title: const Text('Sales, last 30 days')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(money(total), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                Text('Completed orders and bookings', style: TextStyle(color: muted(context))),
                const SizedBox(height: 12),
                SizedBox(
                  height: 90,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final d in days)
                      Expanded(child: Container(height: of(d) > 0 ? (of(d) / topDay * 90).clamp(4, 90) : 2, margin: const EdgeInsets.symmetric(horizontal: 1), color: of(d) > 0 ? green : Colors.white12)),
                  ]),
                ),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('${days.first.day}/${days.first.month}', style: TextStyle(color: muted(context), fontSize: 11)),
                  Text('Today', style: TextStyle(color: muted(context), fontSize: 11)),
                ]),
              ]),
            ),
            if (districts.isEmpty) const Empty('No completed sales yet.'),
            for (final e in districts)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.key, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${money(e.value.$1)} · ${e.value.$2} sales', style: TextStyle(color: muted(context))),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: topDistrict > 0 ? e.value.$1 / topDistrict : 0, minHeight: 8),
                ]),
              ),
          ]),
        );
      });
}
