import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'booking.dart';
import 'buyer.dart';
import 'home.dart';
import 'locations.dart';
import 'seller.dart';
import 'shop.dart';
import 'state.dart';
import 'ui.dart';

// MOVE: vehicle hire. A vehicle is an item with a kind, a unit and a quantity.

const moveKinds = <(String, IconData)>[
  ('Auto', Icons.electric_rickshaw),
  ('Taxi & Car', Icons.local_taxi),
  ('SUV', Icons.directions_car_filled),
  ('Pickup & Tempo', Icons.airport_shuttle),
  ('Truck', Icons.local_shipping),
  ('Tractor', Icons.agriculture),
  ('JCB & Machines', Icons.construction),
  ('Other', Icons.more_horiz),
];

const vehiclePapers = <(String, String, bool)>[
  ('rc', 'Registration certificate (commercial)', true),
  ('insurance', 'Insurance', true),
  ('permit', 'Permit (if your vehicle needs one)', false),
  ('licence', 'Driver licence', true),
];

IconData kindIcon(Object? kind) => moveKinds.firstWhere((k) => k.$1 == kind, orElse: () => moveKinds.last).$2;
String vehicleRate(Rec i) => '${money(i['price'])} / ${i['unit'] ?? 'trip'}';
String vehicleCount(Rec i) {
  final n = num0(i['quantity'] ?? 1).toInt();
  return '$n vehicle${n > 1 ? 's' : ''}';
}

String bookingMoney(Rec k) => k['unit'] == 'km' ? '${money(k['rate'])} / km' : money(k['price']);
List<Rec> liveVehicles(Rec b) => [for (final i in b['items'] as List<Rec>) if (i['checked'] == true) i];

/// Areas are "District" (the whole district) or "District/Town".
List<String> areasOf(Rec b) {
  final saved = [for (final a in (b['areas'] as List? ?? [])) '$a'];
  if (saved.isNotEmpty) return saved;
  return [[b['district'], b['locality']].where((x) => '${x ?? ''}'.isNotEmpty).join('/')];
}

bool servesArea(Rec b, String district, String locality) {
  final d = district.toLowerCase(), l = locality.toLowerCase();
  return d.isEmpty ||
      areasOf(b).any((a) {
        final part = a.toLowerCase().split('/');
        return part[0] == d && (part.length < 2 || l.isEmpty || part[1] == l);
      });
}

String areaLabel(String a) {
  final part = a.split('/');
  return part.length > 1 ? part[1] : 'All of ${part[0]}';
}

/// The MOVE page: kinds of vehicle and what is free to book nearby.
class MovePage extends StatelessWidget {
  const MovePage(this.app, {super.key, this.kind});
  final AppState app;
  final String? kind;

  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final c = HomeColors(context);
        final shops = app.nearby.where((b) => b['type'] == 'move').toList();
        final rows = [
          for (final b in shops)
            for (final i in liveVehicles(b))
              if (kind == null || i['kind'] == kind) (b, i)
        ];
        final place = app.locality.isEmpty ? app.district : app.locality;
        TextStyle style(double size, Color color, {bool bold = true}) =>
            TextStyle(fontFamily: homeFont, fontSize: size, color: color, height: 1.25, fontWeight: bold ? FontWeight.w800 : FontWeight.w500);

        Widget box((String, IconData) k) {
          final n = shops.fold(0, (t, b) => t + liveVehicles(b).where((i) => i['kind'] == k.$1).length);
          return Material(
            color: c.tile,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.line)),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => push(context, MovePage(app, kind: k.$1)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(k.$2, size: 28, color: c.green),
                  const SizedBox(height: 10),
                  Text(k.$1, style: style(15, c.ink)),
                  Text(n == 0 ? 'Coming soon' : '$n listed', style: style(12, c.soft, bold: false)),
                ]),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: c.bg,
          appBar: AppBar(backgroundColor: c.bg, title: Text(kind ?? 'MOVE', style: style(22, c.ink))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            if (kind == null) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.line)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Hire a vehicle near you', style: style(18, c.ink)),
                      const SizedBox(height: 4),
                      Text('For people, goods and work sites', style: style(12, c.soft, bold: false)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.local_shipping, size: 46, color: c.green),
                ]),
              ),
              for (var i = 0; i < moveKinds.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: box(moveKinds[i])),
                      const SizedBox(width: 10),
                      Expanded(child: box(moveKinds[i + 1])),
                    ]),
                  ),
                ),
              const Heading('Available near you'),
            ],
            for (final (b, i) in rows) VehicleRow(app, b, i),
            if (rows.isEmpty) Empty('No vehicles in $place yet.'),
          ]),
        );
      });
}

class VehicleRow extends StatelessWidget {
  const VehicleRow(this.app, this.b, this.item, {super.key});
  final AppState app;
  final Rec b, item;
  @override
  Widget build(BuildContext context) {
    final reviews = num0(b['reviews_count']).toInt();
    return Panel(
      padding: 10,
      onTap: () => push(context, ShopPage(app, '${b['id']}')),
      child: Row(children: [
        firstPhoto(item) != null
            ? Photo(firstPhoto(item), width: 64, height: 64)
            : SizedBox(width: 64, height: 64, child: Icon(kindIcon(item['kind']), size: 34, color: accent(context))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${b['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            Text('${item['name']} · ${vehicleCount(item)}', style: TextStyle(color: muted(context), fontSize: 12)),
            Text(vehicleRate(item), style: TextStyle(color: accent(context), fontWeight: FontWeight.w900)),
            Text('★ ${reviews == 0 ? 'New' : '${b['rating']} ($reviews)'}', style: const TextStyle(fontSize: 12)),
          ]),
        ),
        FilledButton(onPressed: () => bookVehicle(context, app, b, item), child: const Text('Book')),
      ]),
    );
  }
}

Future<void> bookVehicle(BuildContext context, AppState app, Rec b, Rec item) async {
  if (app.me == null) {
    toast('Please log in or create an account to continue.');
    app.leaveGuest();
    return;
  }
  if (b['status'] != 'Open') return toast('This owner is closed right now', error: true);
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => MoveSheet(app, b, item),
  );
  if (ok != true) return;
  toast('Request sent. The owner will accept it.');
  app.tab = 3;
  app.showServices = true;
  navigator.currentState?.popUntil((r) => r.isFirst);
  app.changed();
  await app.refresh();
}

/// When and where. It stays open when the server says no.
class MoveSheet extends StatefulWidget {
  const MoveSheet(this.app, this.biz, this.item, {super.key});
  final AppState app;
  final Rec biz, item;
  @override
  State<MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends State<MoveSheet> {
  late final bool byDay = widget.item['unit'] == 'day';
  late DateTime date = DateUtils.addDaysToDate(DateUtils.dateOnly(DateTime.now()), 1);
  TimeOfDay time = const TimeOfDay(hour: 10, minute: 0);
  late final length = TextEditingController(text: byDay ? '1' : '4');
  // Start with the address used last time.
  late final pickup = TextEditingController(
      text: widget.app.myBookings.where((k) => '${k['address'] ?? ''}'.isNotEmpty).map((k) => '${k['address']}').firstOrNull ?? '');
  final drop = TextEditingController();
  Map<dynamic, dynamic>? slots;
  String? problem;
  bool busy = false;
  int asked = 0;

  @override
  void initState() {
    super.initState();
    check();
  }

  int get minutes {
    final n = int.tryParse(length.text.trim()) ?? 0;
    return n >= 1 && n <= (byDay ? 30 : 24) ? n * (byDay ? 1440 : 60) : 0;
  }

  String get start => '${ymd(date)}T${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00';

  Future<void> check() async {
    final mine = ++asked;
    setState(() => slots = null);
    if (minutes == 0) return;
    try {
      final r = await widget.app.api.rpc('move_slots', {'p_item': widget.item['id'], 'p_start': start, 'p_minutes': minutes});
      if (mounted && mine == asked && r is Map) setState(() => slots = r);
    } catch (e) {
      debugPrint('slots: $e'); // the server checks again on send
    }
  }

  Future<void> send() async {
    if (minutes == 0) return setState(() => problem = byDay ? 'Enter 1 to 30 days' : 'Enter 1 to 24 hours');
    if (pickup.text.trim().isEmpty) return setState(() => problem = 'Enter the pickup point or work site');
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      await widget.app.api.rpc('create_move_booking', {
        'p_item': widget.item['id'],
        'p_start': start,
        'p_minutes': minutes,
        'p_pickup': pickup.text.trim(),
        'p_drop': drop.text.trim().isEmpty ? null : drop.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        problem = friendlyError(e);
      });
      await check();
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final full = slots != null && slots!['free'] == false;
    final unit = item['unit'];
    final total = num0(item['price']) * (unit == 'hour' ? minutes / 60 : (unit == 'day' ? minutes / 1440 : 1));
    final busyTimes = [for (final x in (slots?['busy'] as List? ?? [])) '${x['from']} to ${x['to']}'];
    final times = [for (final t in (slots?['times'] as List? ?? [])) '$t'];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${item['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text('${widget.biz['name']} · ${vehicleRate(item)} · ${vehicleCount(item)}', style: TextStyle(color: muted(context), fontSize: 12)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.event, size: 18),
                  label: Text(ymd(date)),
                  onPressed: () async {
                    final today = DateUtils.dateOnly(DateTime.now());
                    final d = await showDatePicker(context: context, initialDate: date, firstDate: today, lastDate: DateUtils.addDaysToDate(today, 179));
                    if (d == null || !mounted) return;
                    date = d;
                    check();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.schedule, size: 18),
                  label: Text(slotText(time)),
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: time, helpText: 'START TIME');
                    if (t == null || !mounted) return;
                    time = t;
                    check();
                  },
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: length,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: byDay ? 'For how many days' : 'For how many hours'),
              onChanged: (_) => check(),
            ),
            const SizedBox(height: 12),
            TextField(controller: pickup, maxLength: 400, minLines: 1, maxLines: 3, decoration: const InputDecoration(labelText: 'Pickup point or work site *', counterText: '')),
            const SizedBox(height: 12),
            TextField(controller: drop, maxLength: 400, decoration: const InputDecoration(labelText: 'Drop (optional)', counterText: '')),
            const SizedBox(height: 12),
            if (problem != null) Text(problem!, style: const TextStyle(color: Color(0xFFF43F5E), fontWeight: FontWeight.w800)),
            if (full) ...[
              const Text('Not available, choose another time', style: TextStyle(color: Color(0xFFF43F5E), fontWeight: FontWeight.w900)),
              Text('Booked that day: ${busyTimes.isEmpty ? 'all vehicles are out' : busyTimes.join(', ')}', style: TextStyle(color: muted(context), fontSize: 12)),
              if (times.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Free start times that day', style: TextStyle(color: muted(context), fontSize: 12)),
                Wrap(spacing: 8, children: [
                  for (final t in times)
                    ActionChip(
                      label: Text(t),
                      onPressed: () {
                        final at = slotAt(ymd(date), t);
                        if (at == null) return;
                        time = TimeOfDay.fromDateTime(at);
                        check();
                      },
                    ),
                ]),
              ],
            ] else ...[
              if (unit != 'km' && minutes > 0) Line('Estimated total', money(total.round()), bold: true),
              const SizedBox(height: 8),
              FilledButton(onPressed: busy ? null : send, child: Text(busy ? 'Sending…' : 'Send request')),
              const SizedBox(height: 6),
              Text('Pay the owner directly. Booked only after the owner accepts.', style: TextStyle(color: muted(context), fontSize: 12)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Where the owner takes work: a whole district or some of its towns.
class AreaPicker extends StatefulWidget {
  const AreaPicker({super.key, required this.state, required this.district, required this.areas, required this.onChanged});
  final String state, district;
  final List<String> areas;
  final void Function(List<String>) onChanged;
  @override
  State<AreaPicker> createState() => _AreaPickerState();
}

class _AreaPickerState extends State<AreaPicker> {
  String? picked;

  void toggle(String a) {
    final d = a.split('/').first;
    var list = [...widget.areas];
    if (list.contains(a)) {
      list.remove(a);
    } else {
      // A whole district and its towns never both stay chosen.
      list = [...list.where((x) => a == d ? x.split('/').first != d : x != d), a];
    }
    widget.onChanged(list);
  }

  @override
  Widget build(BuildContext context) {
    final districts = india[widget.state] ?? const <String>[];
    final d = picked ?? widget.district;
    final chosen = districts.contains(d) ? d : '';
    final towns = widget.state == 'Odisha' ? localities[chosen] ?? const <String>[] : const <String>[];
    Widget chip(String a, String label) => FilterChip(label: Text(label), selected: widget.areas.contains(a), onSelected: (_) => toggle(a));
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Areas you operate in *', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        PlaceField('Add areas from district', chosen, districts, (v) => setState(() => picked = v)),
        if (chosen.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [chip(chosen, 'Whole district'), for (final t in towns) chip('$chosen/$t', t)]),
        ],
        const SizedBox(height: 6),
        Text('Selected: ${widget.areas.isEmpty ? 'none' : widget.areas.map(areaLabel).join(', ')}', style: TextStyle(color: muted(context), fontSize: 12)),
      ]),
    );
  }
}

/// The owner's vehicles, on the catalog tab.
class OwnerVehicles extends StatelessWidget {
  const OwnerVehicles(this.app, this.b, {super.key});
  final AppState app;
  final Rec b;
  @override
  Widget build(BuildContext context) {
    final items = b['items'] as List<Rec>;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Heading('Vehicles — ${b['name']}',
          trailing: TextButton.icon(onPressed: () => push(context, VehicleForm(app, b)), icon: const Icon(Icons.add), label: const Text('Add'))),
      if (items.isEmpty) const Empty('No vehicles yet. Tap Add.'),
      for (final i in items)
        Panel(
          padding: 10,
          child: Row(children: [
            Icon(kindIcon(i['kind']), size: 34, color: accent(context)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${i['kind']} · ${vehicleRate(i)} · ${vehicleCount(i)}', style: TextStyle(color: muted(context), fontSize: 12)),
                Text(
                  i['checked'] == true ? 'Approved' : ('${i['check_note'] ?? ''}'.isNotEmpty ? 'Not approved: ${i['check_note']}' : 'Waiting for SORTED to check'),
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: i['checked'] == true ? accent(context) : ('${i['check_note'] ?? ''}'.isNotEmpty ? const Color(0xFFF43F5E) : Colors.amber.shade700)),
                ),
              ]),
            ),
            IconButton(tooltip: 'Edit vehicle', onPressed: () => push(context, VehicleForm(app, b, edit: i)), icon: const Icon(Icons.edit_outlined)),
            IconButton(
              tooltip: 'Delete vehicle',
              onPressed: () async {
                if (!await confirm(context, 'Delete ${i['name']}?', yes: 'Delete')) return;
                await app.run(() async => app.api.delete('items', '${i['id']}'), 'Vehicle deleted');
              },
              icon: const Icon(Icons.delete_outline, color: Color(0xFFF43F5E)),
            ),
          ]),
        ),
    ]);
  }
}

class VehicleForm extends StatefulWidget {
  const VehicleForm(this.app, this.biz, {super.key, this.edit});
  final AppState app;
  final Rec biz;
  final Rec? edit;
  @override
  State<VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends State<VehicleForm> {
  late final Rec e = widget.edit ?? {};
  late String kind = '${e['kind'] ?? 'Auto'}';
  late String unit = '${e['unit'] ?? 'trip'}';
  late int gap = num0(e['buffer_min']).toInt();
  late final name = TextEditingController(text: '${e['name'] ?? ''}'),
      price = TextEditingController(text: e['price'] == null ? '' : money(e['price']).substring(1)),
      quantity = TextEditingController(text: '${e['quantity'] ?? 1}'),
      reg = TextEditingController(text: '${e['reg_no'] ?? ''}'),
      desc = TextEditingController(text: '${e['description'] ?? ''}');
  late final List<Object> photos = [...photosOf(e)];
  late final String id = widget.edit == null ? 'item_${newId()}' : '${e['id']}';
  final papers = <String, Uint8List>{}; // picked now, uploaded on Save
  late bool inserted = widget.edit != null;
  bool busy = false;

  bool uploaded(String k) => widget.app.vehicleDocs.any((d) => d['item_id'] == id && d['kind'] == k);

  Future<void> save() async {
    final app = widget.app;
    final amount = num0(price.text), count = int.tryParse(quantity.text.trim()) ?? 0;
    if (name.text.trim().isEmpty || amount <= 0) return toast('Enter the model and price', error: true);
    if (count < 1 || count > 100) return toast('Number of vehicles must be 1 to 100', error: true);
    if (reg.text.trim().isEmpty) return toast('Enter the registration number', error: true);
    for (final (k, label, needed) in vehiclePapers) {
      if (needed && !papers.containsKey(k) && !uploaded(k)) return toast('Upload: $label', error: true);
    }
    setState(() => busy = true);
    final ok = await app.run(() async {
      final urls = <String>[];
      for (final p in photos) {
        urls.add(p is Uint8List ? await app.api.upload(p) : p as String);
      }
      final row = <String, dynamic>{
        'name': name.text.trim(),
        'price': amount,
        'description': desc.text.trim(),
        'photos': urls,
        'kind': kind,
        'unit': unit,
        'quantity': count,
        'buffer_min': gap,
        'reg_no': reg.text.trim(),
      };
      // A failed paper upload must not add the vehicle twice on the next try.
      if (inserted) {
        await app.api.update('items', id, row);
      } else {
        await app.api.insert('items', {'id': id, 'business_id': widget.biz['id'], ...row});
        inserted = true;
      }
      for (final entry in papers.entries) {
        final path = await app.api.uploadDoc(entry.value);
        await app.api.saveVehicleDoc({'item_id': id, 'kind': entry.key, 'path': path, 'uploaded_at': DateTime.now().toUtc().toIso8601String()});
      }
    }, 'Saved. SORTED checks the papers before buyers see it.');
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context);
  }

  Widget field(TextEditingController c, String label, {TextInputType? type, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, keyboardType: type, maxLines: lines, decoration: InputDecoration(labelText: label)),
      );

  Widget choose<T>(String label, T value, List<(T, String)> from, void Function(T) set) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<T>(
          value: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [for (final (v, text) in from) DropdownMenuItem(value: v, child: Text(text))],
          onChanged: (v) => setState(() => set(v as T)),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.edit == null ? 'Add Vehicle' : 'Edit Vehicle')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            choose<String>('Type', kind, [for (final (k, _) in moveKinds) (k, k)], (v) => kind = v),
            field(name, 'Make and model *'),
            field(price, 'Price (₹) *', type: const TextInputType.numberWithOptions(decimal: true)),
            choose<String>('Per', unit, const [('trip', 'Trip'), ('km', 'Km'), ('hour', 'Hour'), ('day', 'Day')], (v) => unit = v),
            field(quantity, 'Identical vehicles', type: TextInputType.number),
            choose<int>('Gap between jobs', gap, [
              (0, 'None'),
              (30, '30 minutes'),
              (60, '1 hour'),
              (120, '2 hours'),
              if (![0, 30, 60, 120].contains(gap)) (gap, '$gap minutes'),
            ], (v) => gap = v),
            field(reg, 'Registration number(s) *'),
            Text('Photos (up to 5)', style: TextStyle(color: muted(context))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < photos.length; i++)
                GestureDetector(
                  onTap: () => setState(() => photos.removeAt(i)),
                  child: Stack(children: [
                    photos[i] is Uint8List ? Image.memory(photos[i] as Uint8List, width: 84, height: 84, fit: BoxFit.cover) : Photo(photos[i] as String, width: 84, height: 84),
                    const Positioned(right: 0, top: 0, child: CircleAvatar(radius: 12, backgroundColor: Colors.black87, child: Icon(Icons.close, size: 14, color: Colors.white))),
                  ]),
                ),
              if (photos.length < 5)
                OutlinedButton(
                  onPressed: () async {
                    final bytes = await pickPhoto();
                    if (bytes != null && mounted) setState(() => photos.add(bytes));
                  },
                  child: const Icon(Icons.add_a_photo_outlined),
                ),
            ]),
            const SizedBox(height: 12),
            field(desc, 'Description', lines: 3),
            const Heading('Vehicle papers'),
            for (final (k, label, needed) in vehiclePapers)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final bytes = await docPicker(ImageSource.gallery);
                    if (bytes != null && mounted) setState(() => papers[k] = bytes);
                  },
                  icon: const Icon(Icons.upload_file_outlined),
                  label: Text('$label${needed ? ' *' : ''}${papers.containsKey(k) ? ' · Selected ✓' : (uploaded(k) ? ' · Uploaded ✓' : '')}'),
                ),
              ),
            Text('Only commercially registered vehicles are approved. Only SORTED\'s admin sees these papers. With several vehicles, upload all their papers as one PDF on the website.',
                style: TextStyle(color: muted(context), fontSize: 12)),
            const SizedBox(height: 12),
            FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Saving…' : 'Save vehicle')),
          ]),
        ),
      );
}
