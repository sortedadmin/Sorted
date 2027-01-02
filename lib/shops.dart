import 'package:flutter/material.dart';

import 'api.dart';
import 'locations.dart';
import 'papers.dart';
import 'state.dart';
import 'ui.dart';
import 'vehicles.dart';

Future<void> reject(BuildContext context, AdminState app, Rec s) async {
  final why = await ask(context, 'Reject ${s['name']}', 'Reason (the seller sees this)');
  if (why != null) await app.setApproval(s, 'rejected', 'Shop rejected', why);
}

List<Widget> shopDetails(Rec s) => [
      Info('Type', '${s['type']} · ${s['category']}'),
      Info('About', s['description']),
      Info('Address', s['address']),
      Info('Area', [s['locality'], s['district'], s['state']].where((x) => '${x ?? ''}'.isNotEmpty).join(', ')),
      Info('Shop phone', s['contact']),
      Info('Hours', s['hours']),
      Info('Owner', s['owner_name']),
      Info('Mobile', s['owner_mobile']),
      Info('Email', s['owner_email']),
      Info('Items', s['items']),
    ];

class ApprovalsTab extends StatelessWidget {
  const ApprovalsTab(this.app, {super.key});
  final AdminState app;
  @override
  Widget build(BuildContext context) {
    final list = app.pending;
    return RefreshIndicator(
      onRefresh: app.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (list.isEmpty) const Empty('No shops are waiting.'),
        for (final s in list)
          Panel(
            key: ValueKey(s['id']),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Cover(s['cover_image']),
              const SizedBox(height: 8),
              Text('${s['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              ...shopDetails(s),
              Info('FSSAI no.', s['fssai_no']),
              Info('GST/Udyam', s['gst_no']),
              const SizedBox(height: 10),
              if (app.working.contains(s['id'])) const Saving() else Row(children: [
                Expanded(child: FilledButton(onPressed: () => app.setApproval(s, 'approved', 'Shop approved'), child: const Text('Approve'))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton(onPressed: () => reject(context, app, s), child: const Text('Reject', style: TextStyle(color: rose)))),
              ]),
              TextButton(onPressed: () => push(context, ShopDetail(app, '${s['id']}')), child: const Text('Documents and items')),
            ]),
          ),
      ]),
    );
  }
}

class ShopsTab extends StatefulWidget {
  const ShopsTab(this.app, {super.key});
  final AdminState app;
  @override
  State<ShopsTab> createState() => _ShopsTabState();
}

class _ShopsTabState extends State<ShopsTab> {
  String q = '', status = 'all';
  String? region, district;

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final list = app.shops.where((s) {
      if (status != 'all' && s['approval'] != status) return false;
      if (region != null && s['state'] != region) return false;
      if (district != null && s['district'] != district) return false;
      return q.isEmpty || '${s['name']} ${s['owner_name']} ${s['locality']} ${s['contact']}'.toLowerCase().contains(q);
    }).toList();
    final states = <String>{for (final s in app.shops) '${s['state']}'}.toList()..sort();
    final districts = <String>{
      for (final s in app.shops)
        if (s['state'] == region) '${s['district']}'
    }.toList()
      ..sort();
    Widget filter(String label, String? value, List<String> options, void Function(String?) set) => Expanded(
          child: DropdownButtonFormField<String?>(
            key: ValueKey('$label$region'),
            value: options.contains(value) ? value : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('All')),
              for (final o in options) DropdownMenuItem<String?>(value: o, child: Text(o, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => set(v)),
          ),
        );
    return RefreshIndicator(
      onRefresh: app.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(decoration: const InputDecoration(labelText: 'Search shop, owner or phone'), onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
        const SizedBox(height: 10),
        Row(children: [
          filter('State', region, states.where(india.containsKey).toList(), (v) {
            region = v;
            district = null;
          }),
          const SizedBox(width: 10),
          filter('District', district, districts, (v) => district = v),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, children: [
          for (final x in ['all', 'approved', 'pending', 'rejected', 'suspended'])
            ChoiceChip(label: Text(x), selected: status == x, onSelected: (_) => setState(() => status = x)),
        ]),
        const SizedBox(height: 10),
        if (list.isEmpty) const Empty('No shops found.'),
        for (final s in list)
          Panel(
            onTap: () => push(context, ShopDetail(app, '${s['id']}')),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s['name']}${isCertified(s) ? '  ✔️' : ''}${s['premium'] == true ? '  ⭐' : ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${s['category']} · ${s['district']}', style: TextStyle(color: muted(context), fontSize: 12)),
                ]),
              ),
              Pill('${s['approval']}'),
            ]),
          ),
      ]),
    );
  }
}

class ShopDetail extends StatefulWidget {
  const ShopDetail(this.app, this.id, {super.key});
  final AdminState app;
  final String id;
  @override
  State<ShopDetail> createState() => _ShopDetailState();
}

class _ShopDetailState extends State<ShopDetail> {
  List<Rec>? items;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await widget.app.api.items(widget.id);
      if (mounted) setState(() => items = r);
    } catch (e) {
      toast(friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Live(widget.app, (context) {
        final app = widget.app;
        final s = app.shop(widget.id);
        if (s == null) return Scaffold(appBar: AppBar(), body: const Empty('This shop no longer exists.'));
        final approval = '${s['approval']}';
        return Scaffold(
          appBar: AppBar(title: Text('${s['name']}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Cover(s['cover_image']),
            const SizedBox(height: 10),
            Row(children: [Pill(approval), const SizedBox(width: 8), Expanded(child: Text('${s['review_note'] ?? ''}'))]),
            const SizedBox(height: 10),
            Panel(child: Column(children: shopDetails(s))),
            Papers(app, s),
            if (s['type'] == 'move') Vehicles(app, s),
            if (approval == 'approved')
              SwitchListTile(
                title: const Text('Featured on home'),
                value: s['premium'] == true,
                onChanged: (on) => app.run(() async => app.api.rpc('admin_feature', {'p_id': s['id'], 'p_on': on}), on ? 'Shop featured' : 'Removed from featured'),
              ),
            if (app.working.contains(s['id'])) const Saving(),
            if (approval != 'approved' && !app.working.contains(s['id']))
              FilledButton(
                onPressed: () => app.setApproval(s, 'approved', approval == 'suspended' ? 'Shop restored' : 'Shop approved'),
                child: Text(approval == 'suspended' ? 'Restore shop' : 'Approve'),
              ),
            if (approval == 'pending' && !app.working.contains(s['id'])) OutlinedButton(onPressed: () => reject(context, app, s), child: const Text('Reject')),
            if (approval == 'approved' && !app.working.contains(s['id']))
              OutlinedButton(
                onPressed: () async {
                  final why = await ask(context, 'Suspend ${s['name']}', 'Reason (the seller sees this)');
                  if (why != null) await app.setApproval(s, 'suspended', 'Shop suspended', why);
                },
                child: const Text('Suspend shop'),
              ),
            TextButton(
              onPressed: () async {
                if (!await confirm(context, 'Permanently remove ${s['name']} and all its items? This cannot be undone.', 'Remove')) return;
                await app.run(() async => app.api.rpc('admin_delete_shop', {'p_id': s['id']}), 'Shop removed');
              },
              child: const Text('Remove shop', style: TextStyle(color: rose)),
            ),
            const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Items', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
            if (items == null) const Center(child: CircularProgressIndicator()),
            if (items?.isEmpty ?? false) const Empty('No items.'),
            for (final i in items ?? const <Rec>[])
              Card(
                child: ListTile(
                  leading: (i['photos'] as List?)?.isNotEmpty == true
                      ? Image.network('${(i['photos'] as List).first}', cacheWidth: 150, width: 48, height: 48, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image))
                      : Text('${i['emoji'] ?? '📦'}', style: const TextStyle(fontSize: 26)),
                  title: Text('${i['name']}'),
                  subtitle: Text(money(i['price'])),
                  trailing: IconButton(
                    tooltip: 'Remove item',
                    icon: const Icon(Icons.delete_outline, color: rose),
                    onPressed: () async {
                      if (!await confirm(context, 'Remove ${i['name']}?', 'Remove')) return;
                      if (await app.run(() async => app.api.rpc('admin_delete_item', {'p_id': i['id']}), 'Item removed')) await load();
                    },
                  ),
                ),
              ),
          ]),
        );
      });
}
