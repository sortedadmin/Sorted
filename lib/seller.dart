import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'bill.dart';
import 'booking.dart';
import 'extras.dart';
import 'buyer.dart';
import 'locations.dart';
import 'move.dart';
import 'shop.dart';
import 'state.dart';
import 'ui.dart';

class SellerShell extends StatelessWidget {
  const SellerShell(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final tab = app.tab.clamp(0, 4);
        return PopScope(
          canPop: tab == 0,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) go(app, 0);
          },
          child: Scaffold(
            appBar: AppBar(title: const Logo(), actions: [Bell(app)]),
            body: switch (tab) {
              0 => Dashboard(app),
              1 => BusinessesTab(app),
              2 => CatalogTab(app),
              3 => SellerOrders(app),
              _ => AccountSection(app, 'Business Owner', extra: [
                  Panel(
                    child: Column(children: [
                      Line('Businesses', '${app.myBiz.length}', bold: true),
                      Line('Total Orders', '${app.shopOrders.length + app.shopBookings.length}', bold: true),
                    ]),
                  ),
                ]),
            },
            bottomNavigationBar: NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) {
                app.highlight = null;
                go(app, i);
              },
              destinations: [
                const NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Dashboard'),
                const NavigationDestination(icon: Icon(Icons.storefront_outlined), label: 'Businesses'),
                NavigationDestination(icon: const Icon(Icons.inventory_2_outlined), label: app.activeBiz?['type'] == 'move' ? 'Vehicles' : 'Products'),
                NavigationDestination(
                    icon: Badge(isLabelVisible: app.newWork > 0, label: Text('${app.newWork}'), child: const Icon(Icons.receipt_long_outlined)),
                    label: 'Orders'),
                const NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
              ],
            ),
          ),
        );
      });
}

void go(AppState app, int tab) {
  app.tab = tab;
  app.changed();
}

class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key, this.onTap});
  final String label, value;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Panel(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(color: muted(context), fontSize: 12, fontWeight: FontWeight.w700)),
            FittedBox(child: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
          ]),
        ),
      );
}

class Dashboard extends StatelessWidget {
  const Dashboard(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final mine = app.myBiz;
    if (mine.isEmpty) {
      return ListView(children: [Empty('No businesses yet.', action: 'Register your first business', onAction: () => go(app, 1))]);
    }
    final done = app.shopOrders.where((o) => orderDone.contains(o['status'])).toList();
    final served = app.shopBookings.where((o) => o['status'] == 'Completed').toList();
    final today = ymd(DateTime.now());

    // Completed sales for each of the last 7 days, today last.
    final now = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final totals = {for (final d in days) ymd(d): 0.0};
    void add(String key, double amount) {
      if (totals.containsKey(key)) totals[key] = totals[key]! + amount;
    }

    for (final o in done) {
      add(ymd(created(o)), num0(o['total']));
    }
    for (final b in served) {
      add('${b['date']}', num0(b['price']));
    }
    final top = totals.values.fold(1.0, (a, b) => b > a ? b : a);
    final revenue = done.fold(0.0, (s, o) => s + num0(o['total'])) + served.fold(0.0, (s, o) => s + num0(o['price']));

    final sold = <String, (String, int)>{};
    void count(String key, String name, int n) => sold[key] = (name, (sold[key]?.$2 ?? 0) + n);
    for (final o in done) {
      for (final i in (o['items'] as List? ?? []).cast<Map<dynamic, dynamic>>()) {
        count('${i['id'] ?? i['name']}', '${i['name']}', num0(i['qty']).toInt());
      }
    }
    for (final b in served) {
      count('${b['service_id'] ?? b['service_name']}', '${b['service_name']}', 1);
    }
    final best = sold.values.toList()..sort((a, b) => b.$2 - a.$2);
    final low = [
      for (final b in mine)
        for (final i in b['items'] as List<Rec>)
          if (b['type'] == 'products' && i['stock'] != null && num0(i['stock']) <= 5) (b, i)
    ];
    const week = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return RefreshIndicator(
      onRefresh: app.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Stat("Today's Sales", money(totals[today])),
          const SizedBox(width: 12),
          Stat('New Orders', '${app.newWork}', onTap: () => go(app, 3)),
        ]),
        Row(children: [
          Stat('Total Revenue', money(revenue)),
          const SizedBox(width: 12),
          Stat('Total Orders', '${app.shopOrders.length + app.shopBookings.length}'),
        ]),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton.icon(
            onPressed: () => push(context, ReviewsPage(app)),
            icon: const Icon(Icons.star_outline, size: 18),
            label: Text('Reviews (${app.reviews.where((r) => mine.any((b) => b['id'] == r['business_id'])).length})'),
          ),
        ),
        for (final b in mine) ApprovalBanner(b),
        for (final b in mine) DocsBanner(b, onAdd: () => push(context, BusinessForm(app, edit: b))),
        for (final b in mine.where((b) => approvalOf(b) == 'approved'))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton.icon(
              onPressed: () => shareShop(b),
              icon: const Icon(Icons.share_outlined, size: 18),
              label: Text(mine.length > 1 ? 'Share ${b['name']}' : 'Share my shop'),
            ),
          ),
        Panel(
          child: Column(children: [
            Line('Sales, last 7 days', money(totals.values.fold(0.0, (a, b) => a + b)), bold: true),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final d in days)
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(height: 14, child: FittedBox(child: Text(totals[ymd(d)]! > 0 ? money(totals[ymd(d)]) : '', style: TextStyle(color: muted(context))))),
                    Container(
                      height: totals[ymd(d)]! > 0 ? (totals[ymd(d)]! / top * 80).clamp(6, 80) : 2,
                      margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                      color: totals[ymd(d)]! > 0 ? green : Theme.of(context).colorScheme.outlineVariant,
                    ),
                    Text(week[d.weekday - 1], style: TextStyle(color: muted(context), fontSize: 11)),
                  ]),
                ),
            ]),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Heading('Best Sellers'),
            if (best.isEmpty) Text('Appears after your first completed sale.', style: TextStyle(color: muted(context))),
            for (var i = 0; i < best.length && i < 5; i++) Line('${i + 1}.', '${best[i].$1} · ${best[i].$2} sold'),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Heading('Low Stock'),
            if (low.isEmpty) Text('Everything is well stocked.', style: TextStyle(color: muted(context))),
            for (final (b, i) in low)
              InkWell(
                onTap: () {
                  app.activeBizId = '${b['id']}';
                  go(app, 2);
                },
                child: Line('${i['name']}', num0(i['stock']) == 0 ? 'Out of stock' : '${i['stock']} left'),
              ),
          ]),
        ),
      ]),
    );
  }
}

Widget bizPicker(AppState app) => DropdownButtonFormField<String>(
      key: ValueKey('${app.activeBiz?['id']}-${app.myBiz.length}'),
      value: '${app.activeBiz!['id']}',
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Managing'),
      items: [
        for (final b in app.myBiz) DropdownMenuItem(value: '${b['id']}', child: Text('${b['name']}', overflow: TextOverflow.ellipsis)),
      ],
      onChanged: (v) {
        app.activeBizId = v;
        app.changed();
      },
    );

Future<Uint8List?> pickPhoto() async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1400, maxHeight: 1400, imageQuality: 82);
  return f?.readAsBytes();
}

class BusinessesTab extends StatelessWidget {
  const BusinessesTab(this.app, {super.key});
  final AppState app;

  Future<void> changeCover(Rec b) async {
    final bytes = await pickPhoto();
    if (bytes == null) return;
    toast('Uploading…');
    await app.run(() async => app.api.update('businesses', '${b['id']}', {'cover_image': await app.api.upload(bytes)}), 'Cover photo updated');
  }

  @override
  Widget build(BuildContext context) {
    final b = app.activeBiz;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Heading('My Businesses',
          trailing: TextButton.icon(onPressed: () => push(context, BusinessForm(app)), icon: const Icon(Icons.add), label: const Text('Add'))),
      if (b == null)
        Empty('No businesses yet.', action: 'Register your first business', onAction: () => push(context, BusinessForm(app)))
      else ...[
        bizPicker(app),
        const SizedBox(height: 12),
        ApprovalBanner(b),
        Panel(
          padding: 0,
          onTap: () => changeCover(b),
          child: Column(children: [
            AspectRatio(aspectRatio: 16 / 9, child: Photo(b['cover_image'] as String?, emoji: '${b['cover_emoji'] ?? '🏪'}', radius: 0)),
            const Padding(padding: EdgeInsets.all(10), child: Text('Tap to change cover photo', textAlign: TextAlign.center)),
          ]),
        ),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: () => push(context, BusinessForm(app, edit: b)), icon: const Icon(Icons.edit_outlined), label: const Text('Edit'))),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                if (!await confirm(context, 'Delete ${b['name']} and its catalog? This cannot be undone.', yes: 'Delete')) return;
                app.activeBizId = null;
                await app.run(() async => app.api.delete('businesses', '${b['id']}'), 'Business deleted');
              },
              icon: const Icon(Icons.delete_outline, color: Color(0xFFF43F5E)),
              label: const Text('Delete', style: TextStyle(color: Color(0xFFF43F5E))),
            ),
          ),
        ]),
        const Heading('Open / Closed'),
        for (final x in app.myBiz)
          Panel(
            padding: 0,
            child: SwitchListTile(
              title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${x['category']} • ${x['status']}'),
              value: x['status'] == 'Open',
              onChanged: (open) {
                final status = open ? 'Open' : 'Closed';
                app.run(() async => app.api.update('businesses', '${x['id']}', {'status': status}), '${x['name']} is now $status');
              },
            ),
          ),
      ],
    ]);
  }
}

class BusinessForm extends StatefulWidget {
  const BusinessForm(this.app, {super.key, this.edit});
  final AppState app;
  final Rec? edit;
  @override
  State<BusinessForm> createState() => _BusinessFormState();
}

class _BusinessFormState extends State<BusinessForm> {
  static const addNew = '＋ Add new…';
  late final Rec e = widget.edit ?? {};
  TextEditingController text(String key, [String fallback = '']) => TextEditingController(text: '${e[key] ?? fallback}');
  late final name = text('name'),
      desc = text('description'),
      address = text('address'),
      locality = text('locality'),
      phone = text('contact'),
      hours = text('hours', '09:00 AM – 09:00 PM'),
      fee = text('delivery_fee', '40'),
      perDay = text('daily_limit', '1'),
      newCategory = TextEditingController(),
      tagline = text('tagline'),
      fssai = text('fssai_no'),
      drug = text('drug_no'),
      gst = text('gst_no');
  late String colour = '${e['theme'] ?? 'green'}';
  late String logo = '${e['logo_image'] ?? ''}';
  late bool showPhoto = '${e['seller_photo'] ?? ''}'.isNotEmpty;
  Uint8List? newLogo;
  final papers = <String, Uint8List>{}; // picked now, uploaded on Save

  bool uploaded(String kind) => widget.app.docs.any((d) => d['business_id'] == e['id'] && d['kind'] == kind);

  Future<void> takePaper(String kind, ImageSource source) async {
    final bytes = await docPicker(source);
    if (bytes != null && mounted) setState(() => papers[kind] = bytes);
  }

  Widget paper(String kind, String label) => OutlinedButton.icon(
        onPressed: () => takePaper(kind, ImageSource.gallery),
        icon: const Icon(Icons.upload_file_outlined),
        label: Text(papers.containsKey(kind) ? 'Selected ✓' : (uploaded(kind) ? 'Uploaded ✓' : label)),
      );
  late String type = '${e['type'] ?? 'products'}';
  late String region = india.containsKey(e['state']) ? '${e['state']}' : widget.app.region;
  late String district = (india[region] ?? const []).contains(e['district']) ? '${e['district']}' : (e['district'] == null && widget.app.region == region ? widget.app.district : '');
  late String? category = e['category'] as String?;
  late bool delivery = e['delivery_enabled'] == true;
  Uint8List? cover;
  bool busy = false;
  late List<String> areas = [for (final a in (e['areas'] as List? ?? [])) '$a'];
  late Rec place = {'lat': e['lat'], 'lng': e['lng'], 'map_url': e['map_url']};

  List<String> get options {
    final base = type == 'products'
        ? ['Grocery', 'Electronics', 'Fashion', 'Pharmacy', 'Books', 'Furniture', 'Hardware', 'Pets']
        : ['Repairs', 'Beauty', 'Education', 'Home Services', 'Professional Services', 'Automotive'];
    return <String>{
      ...base,
      for (final c in widget.app.categories)
        if (c['type'] == type) '${c['name']}',
      if (category != null && category != addNew) category!,
      addNew,
    }.toList();
  }

  Future<void> save() async {
    final app = widget.app;
    final move = type == 'move';
    final cat = move ? 'Transport' : (category == addNew ? newCategory.text.trim() : (category ?? options.first));
    if ([name, address, locality, phone].any((c) => c.text.trim().isEmpty) || cat.isEmpty || district.isEmpty) {
      return toast('Fill in all the fields marked *', error: true);
    }
    if (move && areas.isEmpty) return toast('Choose the areas you operate in', error: true);
    final limit = int.tryParse(perDay.text.trim()) ?? 0;
    if (type == 'services' && (limit < 1 || limit > 100)) return toast('Bookings per day must be 1 to 100', error: true);
    final need = docFields(type, cat);
    String tidy(TextEditingController c) => c.text.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final numbers = {'fssai_no': tidy(fssai), 'gst_no': tidy(gst), 'drug_no': drug.text.trim()};
    if (numbers['fssai_no']!.isNotEmpty && !RegExp(r'^\d{14}$').hasMatch(numbers['fssai_no']!)) return toast('The FSSAI number has 14 digits', error: true);
    if (numbers['gst_no']!.isNotEmpty && !RegExp(r'^[A-Z0-9-]{10,25}$').hasMatch(numbers['gst_no']!)) return toast('Check the GST or Udyam number', error: true);
    if (numbers['drug_no']!.isNotEmpty && numbers['drug_no']!.length < 4) return toast('Check the drug licence number', error: true);
    if (widget.edit == null) {
      for (final (_, key, label) in need) {
        if (numbers[key]!.isEmpty) return toast('Enter: $label', error: true);
      }
    }
    setState(() => busy = true);
    final ok = await app.run(() async {
      if (!move && category == addNew) {
        try {
          await app.api.insert('categories', {'type': type, 'name': cat});
        } catch (_) {
          // Already there is fine.
        }
      }
      final row = <String, dynamic>{
        'name': name.text.trim(),
        'description': desc.text.trim(),
        'type': type,
        'category': cat,
        'state': region,
        'district': district,
        'locality': locality.text.trim(),
        'address': address.text.trim(),
        'contact': phone.text.trim(),
        'hours': hours.text.trim(),
        ...place,
        if (type == 'services') 'daily_limit': limit,
        if (move) 'areas': areas,
        'delivery_enabled': type == 'products' && delivery,
        'delivery_fee': type == 'products' && delivery ? num0(fee.text) : 0,
        if (cover != null) 'cover_image': await app.api.upload(cover!),
        'theme': colour,
        'tagline': tagline.text.trim().isEmpty ? null : tagline.text.trim(),
        'logo_image': newLogo != null ? await app.api.upload(newLogo!) : (logo.isEmpty ? null : logo),
        for (final n in numbers.entries) n.key: n.value.isEmpty ? null : n.value,
      };
      final bizId = widget.edit != null ? '${e['id']}' : 'bus_${newId()}';
      if (widget.edit != null) {
        await app.api.update('businesses', '${e['id']}', row);
      } else {
        await app.api.insert('businesses', {
          'id': bizId,
          'owner_id': app.me!['id'],
          'distance': '0.1 km',
          'status': 'Open',
          'cover_emoji': move ? '🚚' : (type == 'products' ? '🛍️' : '🛠️'),
          ...row,
        });
        app.activeBizId = bizId;
      }
      final paths = <String, String>{for (final d in app.docs) if (d['business_id'] == bizId) '${d['kind']}': '${d['path']}'};
      for (final entry in papers.entries) {
        paths[entry.key] = await app.api.uploadDoc(entry.value);
        await app.api.saveDoc({'business_id': bizId, 'kind': entry.key, 'path': paths[entry.key], 'uploaded_at': DateTime.now().toUtc().toIso8601String()});
      }
      // Only the chosen photo gets a public copy.
      final old = '${e['seller_photo'] ?? ''}';
      String? public = showPhoto && old.isNotEmpty ? old : null;
      if (showPhoto && paths['photo'] != null && (papers['photo'] != null || public == null)) {
        public = await app.api.upload(papers['photo'] ?? await app.api.downloadDoc(paths['photo']!));
      }
      if (public != (old.isEmpty ? null : old)) await app.api.update('businesses', bizId, {'seller_photo': public});
    }, widget.edit == null ? 'Sent for approval. We will tell you when it is live.' : 'Saved');
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context);
  }

  Widget field(TextEditingController c, String label, {TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, keyboardType: type, decoration: InputDecoration(labelText: label)),
      );

  Widget pick(String label, String value, List<String> from, void Function(String) set, {Key? key}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          key: key,
          value: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [for (final x in from) DropdownMenuItem(value: x, child: Text(x))],
          onChanged: (v) => setState(() => set(v!)),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.edit == null ? 'Add Business' : 'Edit Business')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OutlinedButton.icon(
              onPressed: () async {
                final bytes = await pickPhoto();
                if (bytes != null && mounted) setState(() => cover = bytes);
              },
              icon: const Icon(Icons.photo_outlined),
              label: Text(cover == null ? 'Cover photo (optional)' : 'Cover photo selected ✓'),
            ),
            const SizedBox(height: 12),
            field(name, 'Business Name *'),
            field(desc, 'Description'),
            // A vehicle business stays one, and others can't turn into it.
            if (e['type'] != 'move') ...[
              SegmentedButton<String>(
                segments: [
                  const ButtonSegment(value: 'products', label: Text('Products')),
                  const ButtonSegment(value: 'services', label: Text('Services')),
                  if (widget.edit == null) const ButtonSegment(value: 'move', label: Text('MOVE')),
                ],
                selected: {type},
                onSelectionChanged: (s) => setState(() {
                  type = s.first;
                  category = null;
                }),
              ),
              const SizedBox(height: 12),
            ],
            if (type != 'move') ...[
              pick('Category', category ?? options.first, options, (v) => category = v, key: ValueKey(type)),
              if (category == addNew) field(newCategory, 'New category name *'),
            ],
            PlaceField('State *', region, india.keys.toList(), (v) => setState(() {
                  region = v;
                  district = '';
                })),
            const SizedBox(height: 12),
            PlaceField('District *', district, india[region] ?? const [], (v) => setState(() => district = v)),
            const SizedBox(height: 12),
            field(locality, 'Locality *'),
            field(address, 'Address *'),
            LocationSetter(value: place, onChanged: (v) => setState(() => place = v)),
            field(phone, 'Phone *', type: TextInputType.phone),
            field(hours, 'Hours'),
            if (type == 'move') AreaPicker(state: region, district: district, areas: areas, onChanged: (v) => setState(() => areas = v)),
            if (type == 'services') field(perDay, 'Bookings you can take per day', type: TextInputType.number),
            if (type == 'products') ...[
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Offer delivery'), value: delivery, onChanged: (v) => setState(() => delivery = v)),
              if (delivery) field(fee, 'Delivery fee (₹)', type: TextInputType.number),
            ],
            const Heading('Shop look'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in shopColors.entries)
                IconButton(
                  tooltip: c.value.$1,
                  style: IconButton.styleFrom(backgroundColor: c.value.$2, foregroundColor: Colors.black),
                  icon: Icon(colour == c.key ? Icons.check : null),
                  onPressed: () => setState(() => colour = c.key),
                ),
            ]),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final bytes = await pickPhoto();
                if (bytes != null && mounted) setState(() => newLogo = bytes);
              },
              icon: const Icon(Icons.account_circle_outlined),
              label: Text(newLogo != null ? 'Logo selected ✓' : (logo.isEmpty ? 'Logo (optional)' : 'Change logo')),
            ),
            if (logo.isNotEmpty || newLogo != null)
              TextButton(
                  onPressed: () => setState(() {
                        logo = '';
                        newLogo = null;
                      }),
                  child: const Text('Remove logo')),
            const SizedBox(height: 10),
            TextField(controller: tagline, maxLength: 60, decoration: const InputDecoration(labelText: 'Tagline (shown beside an odd product)')),
            const Heading('Verification'),
            for (final (kind, key, label) in docFields(type, category == addNew ? newCategory.text : (category ?? options.first))) ...[
              field(key == 'fssai_no' ? fssai : (key == 'drug_no' ? drug : gst), label),
              paper(kind, 'Upload certificate photo'),
              const SizedBox(height: 12),
            ],
            OutlinedButton.icon(
              onPressed: () => takePaper('photo', ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(papers.containsKey('photo') ? 'Photo taken ✓' : (uploaded('photo') ? 'Your photo ✓ (retake)' : 'Take your photo, for the blue tick')),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show my photo on my shop page'),
              value: showPhoto,
              onChanged: (v) => setState(() => showPhoto = v!),
            ),
            Text('Documents and your photo are used only to verify your shop. Only SORTED\'s admin can see them, unless you choose to show your photo. Ask SORTED to delete them at any time.',
                style: TextStyle(color: muted(context), fontSize: 12)),
            const SizedBox(height: 12),
            FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving…' : 'Save')),
          ]),
        ),
      );
}

class CatalogTab extends StatelessWidget {
  const CatalogTab(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final b = app.activeBiz;
    if (b == null) {
      return ListView(children: [Empty('Register a business first.', action: 'Go to Businesses', onAction: () => go(app, 1))]);
    }
    if (b['type'] == 'move') {
      return ListView(padding: const EdgeInsets.all(16), children: [
        if (app.myBiz.length > 1) ...[bizPicker(app), const SizedBox(height: 8)],
        OwnerVehicles(app, b),
      ]);
    }
    final items = b['items'] as List<Rec>;
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (app.myBiz.length > 1) ...[bizPicker(app), const SizedBox(height: 8)],
      Heading('Catalog — ${b['name']}',
          trailing: TextButton.icon(onPressed: () => push(context, ItemForm(app, b)), icon: const Icon(Icons.add), label: const Text('Add'))),
      if (items.isEmpty) const Empty('No items yet. Tap Add.'),
      for (final i in items)
        Panel(
          padding: 10,
          child: Row(children: [
            Photo(firstPhoto(i), emoji: itemEmoji(i), width: 52, height: 52, radius: 8),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${i['offer_price'] == null ? money(i['price']) : '${money(i['offer_price'])} offer (was ${money(i['price'])})'} · ${b['type'] == 'products' ? 'Stock: ${i['stock'] ?? 0}' : i['duration'] ?? ''}',
                    style: TextStyle(color: muted(context), fontSize: 12)),
              ]),
            ),
            IconButton(tooltip: 'Edit', onPressed: () => push(context, ItemForm(app, b, edit: i)), icon: const Icon(Icons.edit_outlined)),
            IconButton(
              tooltip: 'Delete',
              onPressed: () async {
                if (!await confirm(context, 'Delete ${i['name']}?', yes: 'Delete')) return;
                await app.run(() async => app.api.delete('items', '${i['id']}'), 'Item deleted');
              },
              icon: const Icon(Icons.delete_outline, color: Color(0xFFF43F5E)),
            ),
          ]),
        ),
    ]);
  }
}

class ItemForm extends StatefulWidget {
  const ItemForm(this.app, this.biz, {super.key, this.edit});
  final AppState app;
  final Rec biz;
  final Rec? edit;
  @override
  State<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<ItemForm> {
  late final Rec e = widget.edit ?? {};
  late final bool products = widget.biz['type'] == 'products';
  late final name = TextEditingController(text: '${e['name'] ?? ''}'),
      price = TextEditingController(text: e['price'] == null ? '' : money(e['price']).substring(1)),
      detail = TextEditingController(text: '${(products ? e['stock'] : e['duration']) ?? (products ? 10 : '30 mins')}'),
      desc = TextEditingController(text: '${e['description'] ?? ''}'),
      offer = TextEditingController(text: e['offer_price'] == null ? '' : money(e['offer_price']).substring(1));
  late String emoji = '${e['emoji'] ?? '📦'}';
  /// Saved photo links and newly picked photo bytes, in order.
  late final List<Object> photos = [...photosOf(e)];
  bool busy = false;

  Future<void> save() async {
    final amount = num0(price.text);
    if (name.text.trim().isEmpty || amount <= 0) return toast('Name and price required', error: true);
    final cut = offer.text.trim().isEmpty ? null : num0(offer.text);
    if (cut != null && (cut <= 0 || cut >= amount)) return toast('The offer price must be lower than the price', error: true);
    final app = widget.app;
    setState(() => busy = true);
    final ok = await app.run(() async {
      final urls = <String>[];
      for (final p in photos) {
        urls.add(p is Uint8List ? await app.api.upload(p) : p as String);
      }
      final about = desc.text.trim();
      final row = <String, dynamic>{
        'name': name.text.trim(),
        'price': amount,
        'offer_price': cut,
        'stock': products ? (int.tryParse(detail.text.trim()) ?? 10) : null,
        'duration': products ? null : (detail.text.trim().isEmpty ? '30 mins' : detail.text.trim()),
        'description': about.isEmpty && !products ? '${name.text.trim()} service' : about,
        'emoji': emoji,
        'photos': urls,
      };
      if (widget.edit == null) {
        await app.api.insert('items', {'id': 'item_${newId()}', 'business_id': widget.biz['id'], ...row});
      } else {
        await app.api.update('items', '${e['id']}', row);
      }
    }, 'Saved');
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context);
  }

  Widget field(TextEditingController c, String label, {TextInputType? type, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, keyboardType: type, maxLines: lines, decoration: InputDecoration(labelText: label)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.edit == null ? (products ? 'Add Product' : 'Add Service') : 'Edit')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Photos (up to 5)', style: TextStyle(color: muted(context))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < photos.length; i++)
                Stack(children: [
                  photos[i] is Uint8List
                      ? Image.memory(photos[i] as Uint8List, width: 84, height: 84, fit: BoxFit.cover)
                      : Photo(photos[i] as String, width: 84, height: 84),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: GestureDetector(
                      onTap: () => setState(() => photos.removeAt(i)),
                      child: const CircleAvatar(radius: 12, backgroundColor: Colors.black87, child: Icon(Icons.close, size: 14, color: Colors.white)),
                    ),
                  ),
                ]),
              if (photos.length < 5)
                OutlinedButton(
                  onPressed: () async {
                    final bytes = await pickPhoto();
                    if (bytes != null && mounted) setState(() => photos.add(bytes));
                  },
                  child: const Icon(Icons.add_a_photo_outlined),
                ),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 4, children: [
              for (final x in const ['📦', '🍎', '🥛', '🎧', '🔌', '💊', '✂️', '💆', '⚡', '🛋️', '👕', '🔧'])
                ChoiceChip(label: Text(x), selected: x == emoji, showCheckmark: false, onSelected: (_) => setState(() => emoji = x)),
            ]),
            const SizedBox(height: 12),
            field(name, 'Name *'),
            field(price, 'Price (₹) *', type: const TextInputType.numberWithOptions(decimal: true)),
            field(offer, 'Offer price (₹, optional)', type: const TextInputType.numberWithOptions(decimal: true)),
            field(detail, products ? 'Stock' : 'Duration', type: products ? TextInputType.number : null),
            field(desc, 'Description', lines: 3),
            FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving…' : 'Save')),
          ]),
        ),
      );
}

/// Accept, decline and progress an order or booking. The database checks codes.
Future<void> setStatus(AppState app, String id, String status, {required bool booking, String? code}) async {
  String? result;
  final ok = await app.run(() async {
    result = '${await app.api.rpc(booking ? 'set_booking_status' : 'set_order_status', {'p_id': id, 'p_status': status, 'p_code': code})}';
  });
  if (!ok) return;
  if (result == 'BAD_CODE') return toast('Incorrect code. Ask the customer.', error: true);
  if (result == 'TOO_MANY') return toast('Too many wrong codes. Try again in an hour.', error: true);
  toast('Marked $status');
}

Future<String?> askCode(BuildContext context, String title) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLength: 4,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: '4-digit code'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Confirm')),
      ],
    ),
  );
}

class SellerOrders extends StatelessWidget {
  const SellerOrders(this.app, {super.key});
  final AppState app;

  Future<void> verify(BuildContext context) async {
    final code = await askCode(context, 'Verify customer code');
    if (code == null || code.isEmpty) return;
    dynamic hit;
    try {
      hit = await app.api.rpc('find_by_code', {'p_code': code});
    } catch (e) {
      return toast(friendlyError(e), error: true);
    }
    if (hit is! Map) return toast('No matching code found.', error: true);
    if (hit['error'] != null) return toast('Too many wrong codes. Try again in an hour.', error: true);
    await app.refresh();
    app.highlight = '${hit['id']}';
    app.showServices = hit['type'] == 'booking';
    app.changed();
    toast('Code matched. The order is at the top.');
  }

  @override
  Widget build(BuildContext context) {
    final orders = app.shopOrders, bookings = app.shopBookings;
    // A seller with only one kind of business sees just that list, without the switch.
    final sells = orders.isNotEmpty || app.myBiz.any((b) => b['type'] == 'products');
    final serves = bookings.isNotEmpty || app.myBiz.any((b) => b['type'] != 'products');
    final services = sells && serves ? app.showServices : serves;
    final list = services ? bookings : orders;
    final sorted = [...list.where((r) => r['id'] == app.highlight), ...list.where((r) => r['id'] != app.highlight)];
    return RefreshIndicator(
      onRefresh: app.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Heading('Orders'),
        FilledButton.icon(onPressed: () => verify(context), icon: const Icon(Icons.verified_outlined), label: const Text('Verify Code')),
        const SizedBox(height: 12),
        if (sells && serves)
          OrderSwitch(
            app,
            newProducts: orders.where((o) => o['status'] == 'Pending').length,
            newServices: bookings.where((o) => o['status'] == 'Requested').length,
          ),
        if (sorted.isEmpty) Empty(services ? 'No bookings yet.' : 'No orders yet.'),
        for (final r in sorted) SellerCard(app, r, services, key: ValueKey('${r['id']}-${r['id'] == app.highlight}')),
      ]),
    );
  }
}

class SellerCard extends StatefulWidget {
  const SellerCard(this.app, this.r, this.booking, {super.key});
  final AppState app;
  final Rec r;
  final bool booking;
  @override
  State<SellerCard> createState() => _SellerCardState();
}

class _SellerCardState extends State<SellerCard> {
  late bool open = widget.r['id'] == widget.app.highlight;

  @override
  Widget build(BuildContext context) {
    final app = widget.app, r = widget.r, booking = widget.booking;
    final id = '${r['id']}';
    final status = '${r['status']}';
    final delivery = r['fulfillment'] == 'delivery';
    final address = r['delivery_address'] is Map ? r['delivery_address'] as Map : null;

    Widget gate(String label, String to) => FilledButton.icon(
          icon: const Icon(Icons.lock_outline, size: 18),
          label: Text(label),
          onPressed: () async {
            final code = await askCode(context, 'Ask the customer for their code');
            if (code != null && code.isNotEmpty) await setStatus(app, id, to, booking: booking, code: code);
          },
        );

    // Accepting a booking, or changing its time, means giving an arrival time.
    final vehicle = booking && r['start_at'] != null; // the buyer already chose the time
    Future<void> arrive(String done) async {
      final time = await askArrival(context, app, r, r['date'], preference: r['preference']);
      if (time != null) await app.run(() async => app.api.rpc('accept_booking', {'p_id': id, 'p_time': time}), done);
    }

    Widget? action;
    if (status == (booking ? 'Requested' : 'Pending')) {
      action = Row(children: [
        Expanded(child: FilledButton(onPressed: () => vehicle ? setStatus(app, id, 'Scheduled', booking: true) : (booking ? arrive('Booking accepted') : setStatus(app, id, 'Preparing', booking: false)), child: const Text('Accept'))),
        const SizedBox(width: 10),
        OutlinedButton(
          onPressed: () => declineWithReason(context, app, r, booking),
          child: const Text('Decline', style: TextStyle(color: Color(0xFFF43F5E))),
        ),
      ]);
    } else if (!open) {
      action = null;
    } else if (booking && status == 'Scheduled') {
      action = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!vehicle) ...[
          OutlinedButton.icon(onPressed: () => arrive('Arrival time changed'), icon: const Icon(Icons.schedule, size: 18), label: const Text('Change arrival time')),
          const SizedBox(height: 6),
        ],
        gate('Mark Completed', 'Completed'),
      ]);
    } else if (!booking && status == 'Preparing') {
      final to = delivery ? 'Out for Delivery' : 'Ready for Pickup';
      action = FilledButton(onPressed: () => setStatus(app, id, to, booking: false), child: Text(delivery ? to : 'Mark $to'));
    } else if (!booking && status == 'Ready for Pickup') {
      action = gate('Confirm Picked Up', 'Picked Up');
    } else if (!booking && status == 'Out for Delivery') {
      action = gate('Confirm Delivered', 'Delivered');
    }

    return Panel(
      highlighted: id == app.highlight,
      onTap: () => setState(() => open = !open),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(booking ? '${r['service_name']}' : '${r['business_name']}', style: const TextStyle(fontWeight: FontWeight.w900))),
          Pill(status),
          Icon(open ? Icons.expand_less : Icons.expand_more),
        ]),
        Line('${r['customer_name']}', booking ? bookingMoney(r) : money(r['total']), bold: true),
        Text(
          booking ? whenText(r) : '${delivery ? 'Delivery' : 'Pickup'} · ${ymd(created(r))} ${clock(created(r))}',
          style: TextStyle(color: muted(context), fontSize: 12),
        ),
        if (booking && r['new_date'] != null) ...[
          const SizedBox(height: 8),
          Text('🕒 Buyer asks for ${r['new_date']} ${r['new_time'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
          Wrap(spacing: 8, children: [
            FilledButton(
                onPressed: () async {
                  final time = await askArrival(context, app, r, r['new_date'], preference: r['new_time']);
                  if (time == null) return;
                  await app.run(() async => app.api.rpc('answer_reschedule', {'p_id': id, 'p_accept': true, 'p_time': time}), 'New date accepted');
                },
                child: const Text('Accept new date')),
            OutlinedButton(
                onPressed: () => app.run(() async => app.api.rpc('answer_reschedule', {'p_id': id, 'p_accept': false}), 'Kept the old date'),
                child: const Text('Keep old date')),
          ]),
        ],
        if (open) ...[
          const Divider(),
          ContactRow(booking || address == null ? r['customer_phone'] : (address['phone'] ?? r['customer_phone'])),
          if ('${r['decline_reason'] ?? ''}'.isNotEmpty) Line('Declined', '${r['decline_reason']}'),
          Line('Phone', '${r['customer_phone'] ?? '—'}'),
          Line('Email', '${r['customer_email'] ?? '—'}'),
          if (booking && '${r['address'] ?? ''}'.isNotEmpty) Line('Address', '${r['address']}'),
          if (vehicle) Line('Duration', '${r['duration'] ?? ''}'),
          if (vehicle && '${r['drop_address'] ?? ''}'.isNotEmpty) Line('Drop', '${r['drop_address']}'),
          if (!booking) ...[
            const SizedBox(height: 8),
            OrderItems(r['items'] as List? ?? const []),
            if (num0(r['delivery_fee']) > 0) Line('Delivery fee', money(r['delivery_fee'])),
            Line('Total', money(r['total']), bold: true),
            if (delivery && address != null) ...[
              Line('Deliver to', '${address['address']}'),
              Line('Delivery phone', '${address['phone']}'),
              if ('${address['notes'] ?? ''}'.isNotEmpty) Line('Note', '${address['notes']}'),
            ] else if (!delivery)
              const Text('Self pickup: ask for the 4-digit code at the counter.'),
          ],
          if (status != 'Cancelled')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(onPressed: () => push(context, BillPage(app, r, booking)), icon: const Icon(Icons.print_outlined, size: 18), label: const Text('Print Bill')),
              ),
            ),
          TextButton.icon(
            onPressed: () => report(context, app, 'Report this buyer', 'submit_user_report', {'p_user': r['customer_id']}),
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: const Text('Report buyer'),
          ),
        ],
        if (action != null) Padding(padding: const EdgeInsets.only(top: 10), child: action),
      ]),
    );
  }
}
