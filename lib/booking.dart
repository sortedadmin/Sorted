import 'package:flutter/material.dart';

import 'api.dart';
import 'extras.dart';
import 'state.dart';
import 'ui.dart';

// The buyer asks for a day; the provider answers with an arrival time.

const preferences = ['Any time', 'Morning', 'Afternoon', 'Evening'];

/// '2027-01-05 at 10:00 AM', or what the buyer asked for while there is no time yet.
String whenText(Rec k) {
  final time = '${k['time'] ?? ''}';
  if (time.isNotEmpty) return '${k['date']} at $time';
  final pref = '${k['preference'] ?? ''}';
  return '${k['date']} · time to be confirmed${pref.isEmpty ? '' : ' (prefers $pref)'}';
}

/// The arrival time as stored, e.g. '02:30 PM'.
String slotText(TimeOfDay t) =>
    '${(t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod).toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} ${t.period == DayPeriod.am ? 'AM' : 'PM'}';

DateTime? slotAt(Object? date, Object? time) {
  final d = DateTime.tryParse('$date');
  final m = RegExp(r'^(\d\d):(\d\d) (AM|PM)$').firstMatch('$time');
  if (d == null || m == null) return null;
  return DateTime(d.year, d.month, d.day, int.parse(m[1]!) % 12 + (m[3] == 'PM' ? 12 : 0), int.parse(m[2]!));
}

/// Asks the provider for a time. Tests replace this.
Future<TimeOfDay?> Function(BuildContext, TimeOfDay) timeAsker = (context, start) => showTimePicker(context: context, initialTime: start, helpText: 'ARRIVAL TIME');

/// Days with no room left. An empty set if it can't be fetched: the server still checks.
Future<Set<String>> fullDays(AppState app, Object? bizId) async {
  try {
    final r = await app.api.rpc('full_days', {'p_business': bizId});
    return r is List ? {for (final d in r) '$d'} : {};
  } catch (_) {
    return {};
  }
}

/// Day, preferred part of the day and (for a new booking) the address.
/// It stays open when the server says no, so nothing typed is lost.
class DaySheet extends StatefulWidget {
  const DaySheet(this.app, {super.key, required this.title, required this.action, required this.full, required this.send, this.address, this.not});
  final AppState app;
  final String title, action;
  final Set<String> full;
  final Future<dynamic> Function(String date, String? preference) send;
  final TextEditingController? address;
  final String? not; // the date already booked
  @override
  State<DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<DaySheet> {
  late final DateTime today = DateUtils.dateOnly(DateTime.now());
  late DateTime? date = firstFree();
  String preference = preferences.first;
  String? problem;
  bool busy = false;
  late Set<String> full = {...widget.full};

  bool free(DateTime d) => !full.contains(ymd(d)) && ymd(d) != widget.not;

  DateTime? firstFree() {
    for (var n = 1; n <= 90; n++) {
      final d = DateTime(today.year, today.month, today.day + n);
      if (free(d)) return d;
    }
    return free(today) ? today : null;
  }

  Future<void> submit() async {
    if (widget.address != null && widget.address!.text.trim().isEmpty) {
      return setState(() => problem = 'Enter the address where the service is needed');
    }
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      await widget.send(ymd(date!), preference == preferences.first ? null : preference);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        problem = friendlyError(e);
        if ('$e'.contains('DAY_FULL')) {
          full = {...full, ymd(date!)};
          date = firstFree();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Heading(widget.title),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(date == null ? 'No free day in the next 90 days' : ymd(date!)),
              onPressed: date == null
                  ? null
                  : () async {
                      final d = await showDatePicker(
                          context: context, initialDate: date, firstDate: today, lastDate: today.add(const Duration(days: 90)), selectableDayPredicate: free);
                      if (d != null) setState(() => date = d);
                    },
            ),
            if (full.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Fully booked days are greyed out.', style: TextStyle(color: muted(context), fontSize: 12))),
            const SizedBox(height: 10),
            const Text('When do you prefer?', style: TextStyle(fontWeight: FontWeight.w800)),
            Wrap(spacing: 8, children: [for (final p in preferences) ChoiceChip(label: Text(p), selected: p == preference, onSelected: (_) => setState(() => preference = p))]),
            const SizedBox(height: 12),
            if (widget.address != null) ...[
              AddressPicker(widget.app, address: widget.address!),
              TextField(controller: widget.address, maxLines: 2, maxLength: 300, decoration: const InputDecoration(labelText: 'Address where the service is needed *')),
            ],
            if (problem != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(problem!, style: const TextStyle(color: Color(0xFFF43F5E), fontWeight: FontWeight.w800))),
            FilledButton(onPressed: busy || date == null ? null : submit, child: Text(busy ? 'Sending…' : widget.action)),
            const SizedBox(height: 6),
            Text('The provider will send you the arrival time.', textAlign: TextAlign.center, style: TextStyle(color: muted(context), fontSize: 12)),
          ]),
        ),
      );
}

Future<void> reschedule(BuildContext context, AppState app, Rec k) async {
  final full = await fullDays(app, k['business_id']);
  if (!context.mounted) return;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => DaySheet(app,
        title: 'Choose another day',
        action: 'Ask for this day',
        full: full,
        not: '${k['date']}',
        send: (date, pref) => app.api.rpc('request_reschedule', {'p_id': k['id'], 'p_date': date, 'p_preference': pref})),
  );
  if (ok != true) return;
  toast(k['status'] == 'Requested' ? 'Date changed' : 'Sent. The provider has to accept it.');
  await app.refresh();
}

/// The provider's side: that day's other bookings, then the arrival time.
Future<String?> askArrival(BuildContext context, AppState app, Rec k, Object? date, {Object? preference}) async {
  final others = app.shopBookings
      .where((o) => o['business_id'] == k['business_id'] && o['id'] != k['id'] && '${o['date']}' == '$date' && o['status'] == 'Scheduled')
      .toList();
  final go = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Arrival time'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$date${'${preference ?? ''}'.isEmpty ? '' : ' · buyer prefers $preference'}', style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(others.isEmpty ? 'No other bookings that day.' : 'Already booked that day:'),
        for (final o in others) Text('• ${o['time']} · ${o['service_name']} · ${o['customer_name']}'),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Choose time')),
      ],
    ),
  );
  if (go != true || !context.mounted) return null;
  final start = switch ('${preference ?? ''}') { 'Afternoon' => 14, 'Evening' => 17, _ => 10 };
  final t = await timeAsker(context, TimeOfDay(hour: start, minute: 0));
  return t == null ? null : slotText(t);
}
