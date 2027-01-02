import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'state.dart';
import 'ui.dart';

// A MOVE business's vehicles: check the papers, then approve or turn down each one.

const _papers = {'rc': 'Registration certificate', 'insurance': 'Insurance', 'permit': 'Permit', 'licence': 'Driver licence'};

class Vehicles extends StatefulWidget {
  const Vehicles(this.app, this.shop, {super.key});
  final AdminState app;
  final Rec shop;
  @override
  State<Vehicles> createState() => _VehiclesState();
}

class _VehiclesState extends State<Vehicles> {
  List<Rec>? list;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    try {
      final r = await widget.app.api.rpc('admin_vehicles', {'p_id': widget.shop['id']}) as List? ?? const [];
      final out = <Rec>[];
      for (final v in r) {
        final docs = <Rec>[
          for (final d in v['docs'] as List? ?? const [])
            {'kind': d['kind'], 'path': d['path'], 'url': await widget.app.api.docUrl('${d['path']}')}
        ];
        out.add({...Map<String, dynamic>.from(v as Map), 'docs': docs});
      }
      if (mounted) setState(() => list = out);
    } catch (e) {
      if (mounted) setState(() => failed = true);
      toast(friendlyError(e), error: true);
    }
  }

  Future<void> check(Rec v, bool ok) async {
    String? why;
    if (!ok) {
      why = await ask(context, 'Reject ${v['name']}', 'Reason (the owner sees this)');
      if (why == null) return;
    }
    if (await widget.app.run(() async => widget.app.api.rpc('admin_check_vehicle', {'p_item': v['id'], 'p_ok': ok, 'p_note': why}), ok ? 'Vehicle approved' : 'Vehicle rejected')) {
      await load();
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Vehicles', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
        if (failed) TextButton(onPressed: load, child: const Text('Try again')),
        if (!failed && list == null) const Saving(),
        if (list?.isEmpty ?? false) const Empty('No vehicles yet.'),
        for (final v in list ?? const <Rec>[])
          Panel(
            key: ValueKey(v['id']),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${v['name']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              Info('Type', '${v['kind']} · ${v['quantity']} vehicle(s)'),
              Info('Price', '${money(v['price'])} / ${v['unit']}'),
              Info('Reg. no.', v['reg_no']),
              Info('Status', v['checked'] == true ? 'Approved' : ('${v['check_note'] ?? ''}'.isNotEmpty ? 'Rejected: ${v['check_note']}' : 'Waiting for you')),
              for (final p in v['photos'] as List? ?? const []) ...[const SizedBox(height: 8), Cover(p)],
              for (final d in v['docs'] as List<Rec>) ...[
                const SizedBox(height: 10),
                Text(_papers[d['kind']] ?? '${d['kind']}'),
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
              if ((v['docs'] as List).isEmpty) const Text('No papers uploaded.'),
              const SizedBox(height: 8),
              Text('Approve only commercially registered vehicles with valid insurance.', style: TextStyle(color: muted(context), fontSize: 12)),
              const SizedBox(height: 8),
              Row(children: [
                if (v['checked'] != true) ...[
                  Expanded(child: FilledButton(onPressed: () => check(v, true), child: const Text('Approve vehicle'))),
                  const SizedBox(width: 10),
                ],
                Expanded(child: OutlinedButton(onPressed: () => check(v, false), child: const Text('Reject vehicle', style: TextStyle(color: rose)))),
              ]),
            ]),
          ),
      ]);
}
