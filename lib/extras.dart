import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'state.dart';
import 'ui.dart';

const slots = ['09:00 AM', '10:30 AM', '11:30 AM', '01:00 PM', '03:30 PM', '05:00 PM'];

// ── Call, WhatsApp, directions ──

/// Opens another app (phone, WhatsApp, Maps). Tests replace this.
Future<bool> Function(Uri) opener = (u) => launchUrl(u, mode: LaunchMode.externalApplication);

Future<void> openOutside(String url) async {
  try {
    if (!await opener(Uri.parse(url))) toast('No app on this phone can open that.', error: true);
  } catch (e) {
    toast('No app on this phone can open that.', error: true);
  }
}

/// Indian numbers typed with or without 0 or +91.
String? phoneDigits(Object? raw) {
  var d = '${raw ?? ''}'.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('0')) d = d.substring(1);
  if (d.length == 10) d = '91$d';
  return d.length >= 11 ? d : null;
}

/// Only a location the seller set: an address typed as text sends buyers to the wrong place.
String? directionsUrl(Rec b) {
  final link = '${b['map_url'] ?? ''}';
  if (link.isNotEmpty) return link;
  if (b['lat'] == null || b['lng'] == null) return null;
  return 'https://www.google.com/maps/dir/?api=1&destination=${b['lat']}%2C${b['lng']}';
}

/// The Google Maps link inside whatever was pasted (sharing a place often adds its name).
String? mapsLink(String pasted) {
  final m = RegExp(r'https://(maps\.app\.goo\.gl/|goo\.gl/maps/|share\.google/|g\.page/|g\.co/|maps\.google\.(com|co\.in)/|(www\.)?google\.(com|co\.in)/maps)\S*').firstMatch(pasted);
  final url = m?.group(0);
  return url == null || url.length > 500 ? null : url;
}

/// Where the phone is now. Tests replace this.
Future<(double, double)> Function() locator = () async {
  if (!await Geolocator.isLocationServiceEnabled()) throw 'Turn on location on your phone and try again.';
  var p = await Geolocator.checkPermission();
  if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
  if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
    throw 'Allow location for SORTED in your phone settings.';
  }
  try {
    final at = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 25)));
    return (at.latitude, at.longitude);
  } catch (e) {
    throw 'Could not find your location. Step outside and try again.';
  }
};

class ContactRow extends StatelessWidget {
  const ContactRow(this.phone, {super.key, this.directions});
  final Object? phone;
  final Rec? directions;
  @override
  Widget build(BuildContext context) {
    final d = phoneDigits(phone);
    final way = directions == null ? null : directionsUrl(directions!);
    if (d == null && way == null) return const SizedBox.shrink();
    Widget button(IconData icon, String label, String url) =>
        IconButton.outlined(onPressed: () => openOutside(url), tooltip: label, icon: Icon(icon, size: 20));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 12, children: [
        if (d != null) button(Icons.call_outlined, 'Call', 'tel:+$d'),
        if (d != null) button(Icons.chat_outlined, 'WhatsApp', 'https://wa.me/$d'),
        if (way != null) button(Icons.directions_outlined, 'Directions', way),
      ]),
    );
  }
}

/// The seller's choice of location: this spot, or a link from Google Maps.
class LocationSetter extends StatefulWidget {
  const LocationSetter({super.key, required this.value, required this.onChanged});
  final Rec value; // lat, lng, map_url
  final void Function(Rec) onChanged;
  @override
  State<LocationSetter> createState() => _LocationSetterState();
}

class _LocationSetterState extends State<LocationSetter> {
  bool busy = false;

  Future<void> here() async {
    setState(() => busy = true);
    try {
      final (lat, lng) = await locator();
      widget.onChanged({'lat': lat, 'lng': lng, 'map_url': null});
      toast('Location added. Press Save.');
    } catch (e) {
      toast('$e', error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> paste() async {
    final c = TextEditingController(text: '${widget.value['map_url'] ?? ''}');
    if (!await formDialog(context, 'Google Maps link', [input(c, 'Paste the link from Google Maps', lines: 2)], yes: 'Use link')) return;
    final link = mapsLink(c.text);
    if (link == null) return toast('That is not a Google Maps link', error: true);
    widget.onChanged({'lat': null, 'lng': null, 'map_url': link});
    toast('Location added. Press Save.');
  }

  @override
  Widget build(BuildContext context) {
    final way = directionsUrl(widget.value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(way == null ? 'Shop location: not set. Buyers will not see Directions.' : 'Shop location: set ✓',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: busy ? null : here,
          icon: const Icon(Icons.my_location, size: 18),
          label: Text(busy ? 'Finding you…' : 'Use my current location'),
        ),
        const Text('Tap this only while you are at the shop.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        OutlinedButton.icon(onPressed: paste, icon: const Icon(Icons.link, size: 18), label: const Text('Paste a Google Maps link')),
        if (way != null)
          Wrap(spacing: 8, children: [
            TextButton(onPressed: () => openOutside(way), child: const Text('Check on map')),
            TextButton(onPressed: () => widget.onChanged({'lat': null, 'lng': null, 'map_url': null}), child: const Text('Remove')),
          ]),
      ]),
    );
  }
}

// ── Offers and back-in-stock ──

class PriceText extends StatelessWidget {
  const PriceText(this.item, {super.key, this.size = 14});
  final Rec item;
  final double size;
  @override
  Widget build(BuildContext context) {
    final now = TextStyle(color: accent(context), fontWeight: FontWeight.w900, fontSize: size);
    if (item['offer_price'] == null) return Text(money(item['price']), style: now);
    return Text.rich(TextSpan(children: [
      TextSpan(text: '${money(item['offer_price'])} ', style: now),
      TextSpan(text: money(item['price']), style: TextStyle(color: muted(context), fontSize: size - 2, decoration: TextDecoration.lineThrough)),
      TextSpan(text: '  OFFER', style: TextStyle(color: Colors.amber.shade700, fontSize: 10, fontWeight: FontWeight.w900)),
    ]));
  }
}

class StockAlertButton extends StatelessWidget {
  const StockAlertButton(this.app, this.item, {super.key});
  final AppState app;
  final Rec item;
  @override
  Widget build(BuildContext context) {
    final on = app.stockAlerts.contains('${item['id']}');
    return OutlinedButton.icon(
      icon: Icon(on ? Icons.notifications_active : Icons.notifications_none, size: 18),
      label: Text(on ? 'Alert on' : 'Notify me'),
      onPressed: () {
        if (app.me == null) {
          toast('Please log in or create an account to continue.');
          app.leaveGuest();
          return;
        }
        app.run(
          () async => on ? app.api.removeStockAlert('${item['id']}') : app.api.insert('stock_alerts', {'item_id': item['id']}),
          on ? 'Alert turned off' : "We'll tell you when it's back",
        );
      },
    );
  }
}

// ── Saved addresses ──

/// Tap a saved address to fill the form, or save the one just typed.
class AddressPicker extends StatelessWidget {
  const AddressPicker(this.app, {super.key, required this.address, this.phone});
  final AppState app;
  final TextEditingController address;
  final TextEditingController? phone;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        return Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final a in app.addresses)
            ActionChip(
              avatar: const Icon(Icons.place_outlined, size: 16),
              label: Text('${a['label']}'),
              onPressed: () {
                address.text = '${a['address']}';
                if ('${a['phone'] ?? ''}'.isNotEmpty) phone?.text = '${a['phone']}';
              },
            ),
          TextButton(
            onPressed: () {
              if (address.text.trim().isEmpty) return toast('Type the address first', error: true);
              editAddress(context, app, text: address.text.trim(), number: phone?.text.trim() ?? '');
            },
            child: const Text('Save this address'),
          ),
        ]);
      });
}

/// A small form in a dialog. Returns true when the user presses the action.
Future<bool> formDialog(BuildContext context, String title, List<Widget> fields, {String yes = 'Save'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: fields)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ],
      ),
    ) ==
    true;

Widget input(TextEditingController c, String label, {bool secret = false, TextInputType? type, int lines = 1, int? max}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(controller: c, obscureText: secret, keyboardType: type, maxLines: lines, maxLength: max, decoration: InputDecoration(labelText: label)),
    );

Future<void> editAddress(BuildContext context, AppState app, {Rec? edit, String text = '', String number = ''}) async {
  final label = TextEditingController(text: '${edit?['label'] ?? 'Home'}'),
      address = TextEditingController(text: '${edit?['address'] ?? text}'),
      phone = TextEditingController(text: '${edit?['phone'] ?? number}');
  final ok = await formDialog(context, edit == null ? 'Save address' : 'Edit address', [
    input(label, 'Name (Home, Shop…)', max: 30),
    input(address, 'Address', lines: 2, max: 400),
    input(phone, 'Phone (optional)', type: TextInputType.phone, max: 20),
  ]);
  if (!ok) return;
  if (label.text.trim().isEmpty || address.text.trim().isEmpty) return toast('Enter a name and an address', error: true);
  final row = {'label': label.text.trim(), 'address': address.text.trim(), 'phone': phone.text.trim()};
  await app.run(() async => edit == null ? app.api.insert('addresses', row) : app.api.update('addresses', '${edit['id']}', row), 'Address saved');
}

class AddressesPage extends StatelessWidget {
  const AddressesPage(this.app, {super.key});
  final AppState app;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        return Scaffold(
          appBar: AppBar(title: const Text('Saved addresses')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (app.addresses.isEmpty) const Empty('No saved addresses yet.'),
            for (final a in app.addresses)
              Card(
                child: ListTile(
                  title: Text('${a['label']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(['${a['address']}', '${a['phone'] ?? ''}'].where((x) => x.isNotEmpty).join('\n')),
                  onTap: () => editAddress(context, app, edit: a),
                  trailing: IconButton(
                    tooltip: 'Delete address',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (!await confirm(context, 'Delete ${a['label']}?', yes: 'Delete')) return;
                      await app.run(() async => app.api.delete('addresses', '${a['id']}'), 'Address deleted');
                    },
                  ),
                ),
              ),
            FilledButton.icon(onPressed: () => editAddress(context, app), icon: const Icon(Icons.add), label: const Text('Add address')),
          ]),
        );
      });
}

// ── Profile ──

Future<void> editProfile(BuildContext context, AppState app) async {
  final name = TextEditingController(text: '${app.me!['name'] ?? ''}'), mobile = TextEditingController(text: '${app.me!['mobile'] ?? ''}');
  if (!await formDialog(context, 'Edit profile', [input(name, 'Name', max: 60), input(mobile, 'Mobile', type: TextInputType.phone, max: 15)])) return;
  if (name.text.trim().isEmpty || phoneDigits(mobile.text) == null) return toast('Enter your name and a 10-digit mobile number', error: true);
  final row = {'name': name.text.trim(), 'mobile': mobile.text.trim()};
  if (await app.run(() async => app.api.update('profiles', '${app.me!['id']}', row), 'Profile updated')) {
    app.me = {...app.me!, ...row};
    app.changed();
  }
}

Future<void> changePassword(BuildContext context, AppState app) async {
  final old = TextEditingController(), next = TextEditingController(), again = TextEditingController();
  final ok = await formDialog(context, 'Change password', [
    input(old, 'Current password', secret: true),
    input(next, 'New password', secret: true),
    input(again, 'New password again', secret: true),
  ], yes: 'Change');
  if (!ok) return;
  if (next.text.length < 6) return toast('Use at least 6 characters', error: true);
  if (next.text != again.text) return toast('The new passwords do not match', error: true);
  try {
    await app.api.signIn('${app.me!['email']}', old.text);
  } catch (e) {
    final m = friendlyError(e);
    return toast(m.startsWith('Invalid email') ? 'Your current password is wrong.' : m, error: true);
  }
  try {
    await app.api.updatePassword(next.text);
    toast('Password changed');
  } catch (e) {
    toast(friendlyError(e), error: true);
  }
}

// ── Bookings: change the time ──

Future<void> reschedule(BuildContext context, AppState app, Rec k) async {
  final now = DateTime.now();
  var date = DateTime.tryParse('${k['date']}') ?? now;
  if (date.isBefore(DateTime(now.year, now.month, now.day))) date = now;
  var time = slots.contains(k['time']) ? '${k['time']}' : '10:30 AM';
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Heading('Choose a new time'),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(ymd(date)),
              onPressed: () async {
                final d = await showDatePicker(context: c, initialDate: date, firstDate: now, lastDate: now.add(const Duration(days: 90)));
                if (d != null) set(() => date = d);
              },
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [for (final s in slots) ChoiceChip(label: Text(s), selected: s == time, onSelected: (_) => set(() => time = s))]),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ask for this time')),
          ]),
        ),
      ),
    ),
  );
  if (ok != true) return;
  await app.run(() async => app.api.rpc('request_reschedule', {'p_id': k['id'], 'p_date': ymd(date), 'p_time': time}), 'Sent. The provider has to accept it.');
}

// ── Seller: decline with a reason, reply to reviews ──

Future<void> declineWithReason(BuildContext context, AppState app, Rec r, bool booking) async {
  final why = TextEditingController();
  final quick = booking ? ['Not available at that time', 'Too far away', 'Service not offered now'] : ['Out of stock', 'Shop is closing', 'Cannot deliver there'];
  final ok = await formDialog(context, 'Decline ${booking ? 'booking' : 'order'}', [
    Wrap(spacing: 6, children: [for (final q in quick) ActionChip(label: Text(q), onPressed: () => why.text = q)]),
    const SizedBox(height: 8),
    input(why, 'Reason (the buyer sees this)', lines: 2, max: 200),
  ], yes: 'Decline');
  if (!ok) return;
  if (why.text.trim().isEmpty) return toast('Give a reason so the buyer knows why', error: true);
  await app.run(() async => app.api.rpc('decline', {'p_kind': booking ? 'booking' : 'order', 'p_id': r['id'], 'p_reason': why.text.trim()}),
      booking ? 'Booking declined' : 'Order declined');
}

class ReviewsPage extends StatelessWidget {
  const ReviewsPage(this.app, {super.key});
  final AppState app;

  Future<void> reply(BuildContext context, Rec r) async {
    final text = TextEditingController(text: '${r['reply'] ?? ''}');
    if (!await formDialog(context, 'Reply to ${r['customer_name']}', [input(text, 'Your reply (everyone can see it)', lines: 3, max: 400)])) return;
    await app.run(() async => app.api.rpc('reply_review', {'p_id': r['id'], 'p_reply': text.text.trim()}), text.text.trim().isEmpty ? 'Reply removed' : 'Reply posted');
  }

  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final mine = {for (final b in app.myBiz) '${b['id']}': b};
        final list = app.reviews.where((r) => mine.containsKey('${r['business_id']}')).toList();
        String about(Rec r) {
          final b = mine['${r['business_id']}']!;
          final item = (b['items'] as List<Rec>).where((i) => i['id'] == r['item_id']);
          return item.isEmpty ? '${b['name']}' : '${b['name']} · ${item.first['name']}';
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Reviews')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (list.isEmpty) const Empty('No reviews yet.'),
            for (final r in list)
              Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(about(r), style: TextStyle(color: muted(context), fontSize: 12)),
                  Text('${'★' * ((r['rating'] as num?)?.toInt() ?? 0)}  ${r['customer_name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${r['comment']}'),
                  if (r['reply'] != null) ReplyBox('${r['reply']}'),
                  Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => reply(context, r), child: Text(r['reply'] == null ? 'Reply' : 'Edit reply'))),
                ]),
              ),
          ]),
        );
      });
}

class ReplyBox extends StatelessWidget {
  const ReplyBox(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: green.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
        child: Text('Shop replied: $text'),
      );
}
