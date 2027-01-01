import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'state.dart';
import 'ui.dart';

// A shop's private papers and its Sorted Certified tick.

String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

bool isCertified(Rec s) => s['certified_until'] != null && '${s['certified_until']}'.compareTo(ymd(DateTime.now())) >= 0;

const _names = {'photo': "Seller's photo", 'gst': 'GST / Udyam', 'fssai': 'FSSAI licence', 'drug': 'Drug licence'};

class Papers extends StatefulWidget {
  const Papers(this.app, this.shop, {super.key});
  final AdminState app;
  final Rec shop;
  @override
  State<Papers> createState() => _PapersState();
}

class _PapersState extends State<Papers> {
  List<Rec>? docs; // kind and signed url
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    try {
      final list = await widget.app.api.rpc('admin_docs', {'p_id': widget.shop['id']}) as List? ?? const [];
      final out = <Rec>[
        for (final d in list) {'kind': d['kind'], 'path': d['path'], 'url': await widget.app.api.docUrl('${d['path']}')}
      ];
      if (mounted) setState(() => docs = out);
    } catch (e) {
      if (mounted) setState(() => failed = true);
      toast(friendlyError(e), error: true);
    }
  }

  Future<void> certify() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Renewing counts from the day the current month ends.
    final current = DateTime.tryParse('${widget.shop['certified_until']}');
    final from = current != null && current.isAfter(today) ? current : today;
    final until = await showDatePicker(
      context: context,
      helpText: 'Certified until',
      initialDate: from.add(const Duration(days: 30)),
      firstDate: today,
      lastDate: from.add(const Duration(days: 400)),
    );
    if (until == null) return;
    await widget.app.run(() async => widget.app.api.rpc('admin_certify', {'p_id': widget.shop['id'], 'p_until': ymd(until)}), 'Certified until ${ymd(until)}');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.shop;
    final on = isCertified(s);
    return Column(children: [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Documents', style: TextStyle(fontWeight: FontWeight.w900)),
          Info('FSSAI no.', s['fssai_no']),
          Info('GST/Udyam', s['gst_no']),
          Info('Drug lic.', s['drug_no']),
          if (failed) TextButton(onPressed: load, child: const Text('Try again')),
          if (!failed && docs == null) const Saving(),
          if (docs?.isEmpty ?? false) const Text('Nothing uploaded yet.'),
          for (final d in docs ?? const <Rec>[]) ...[
            const SizedBox(height: 10),
            Text(_names[d['kind']] ?? '${d['kind']}'),
            const SizedBox(height: 4),
            if ('${d['path']}'.endsWith('.pdf'))
              OutlinedButton(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '${d['url']}'));
                  toast('Link copied. Open it in your browser within 10 minutes.');
                },
                child: const Text('Copy PDF link'),
              )
            else
              Cover(d['url']),
          ],
        ]),
      ),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.verified, color: on ? const Color(0xFF1D9BF0) : muted(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(on ? 'Sorted Certified until ${s['certified_until']}' : (s['certified_until'] == null ? 'Not certified' : 'Expired on ${s['certified_until']}'),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
          const SizedBox(height: 4),
          Text('Check the documents and collect the fee first.', style: TextStyle(color: muted(context), fontSize: 12)),
          const SizedBox(height: 8),
          FilledButton(onPressed: certify, child: Text(s['certified_until'] == null ? 'Give blue tick' : 'Renew blue tick')),
          if (on)
            TextButton(
              onPressed: () async {
                if (!await confirm(context, 'Remove the blue tick from ${s['name']}?', 'Remove')) return;
                await widget.app.run(() async => widget.app.api.rpc('admin_certify', {'p_id': s['id'], 'p_until': null}), 'Blue tick removed');
              },
              child: const Text('Remove blue tick', style: TextStyle(color: rose)),
            ),
        ]),
      ),
    ]);
  }
}
