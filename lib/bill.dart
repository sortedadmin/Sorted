import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'api.dart';
import 'move.dart';
import 'state.dart';

/// A narrow till receipt, like a supermarket bill. The receipt is drawn by
/// Flutter and printed as a picture, so ₹ and Odia or Hindi names come out right.
class BillPage extends StatefulWidget {
  const BillPage(this.app, this.r, this.booking, {super.key});
  final AppState app;
  final Rec r;
  final bool booking;
  @override
  State<BillPage> createState() => _BillPageState();
}

class _BillPageState extends State<BillPage> {
  final paper = GlobalKey();
  double width = 80; // roll width in mm
  bool busy = false;

  Future<void> output({required bool share}) async {
    setState(() => busy = true);
    try {
      final box = paper.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 3);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final format = PdfPageFormat(width * PdfPageFormat.mm, width * PdfPageFormat.mm * image.height / image.width);
      final doc = pw.Document()
        ..addPage(pw.Page(pageFormat: format, margin: pw.EdgeInsets.zero, build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain)));
      final Uint8List bytes = await doc.save();
      final name = 'bill-${billNo(widget.r)}.pdf';
      if (share) {
        await Printing.sharePdf(bytes: bytes, filename: name);
      } else {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: name, format: format);
      }
    } catch (e) {
      debugPrint('bill: $e');
      toast('Could not create the bill. Please try again.', error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bill')),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(child: FilledButton.icon(onPressed: busy ? null : () => output(share: false), icon: const Icon(Icons.print), label: const Text('Print'))),
              const SizedBox(width: 12),
              Expanded(child: OutlinedButton.icon(onPressed: busy ? null : () => output(share: true), icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('Share PDF'))),
            ]),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            SegmentedButton<double>(
              segments: const [ButtonSegment(value: 80, label: Text('80 mm paper')), ButtonSegment(value: 58, label: Text('58 mm paper'))],
              selected: {width},
              onSelectionChanged: (s) => setState(() => width = s.first),
            ),
            const SizedBox(height: 16),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: RepaintBoundary(key: paper, child: Receipt(widget.app, widget.r, widget.booking, width: width == 80 ? 300 : 220)),
            ),
          ]),
        ),
      );
}

String billNo(Rec r) {
  final id = '${r['id']}';
  return id.substring(id.length > 6 ? id.length - 6 : 0).toUpperCase();
}

class Receipt extends StatelessWidget {
  const Receipt(this.app, this.r, this.booking, {super.key, required this.width});
  final AppState app;
  final Rec r;
  final bool booking;
  final double width;

  @override
  Widget build(BuildContext context) {
    final shop = app.biz('${r['business_id']}');
    final delivery = !booking && r['fulfillment'] == 'delivery';
    final drop = delivery && r['delivery_address'] is Map ? r['delivery_address'] as Map : null;
    final address = booking ? '${r['address'] ?? ''}' : '${drop?['address'] ?? ''}';
    final phone = '${drop?['phone'] ?? r['customer_phone'] ?? ''}';
    final items = booking
        ? <Map<dynamic, dynamic>>[{'name': r['unit'] == 'km' ? '${r['service_name']} (${money(r['rate'])} per km)' : r['service_name'], 'qty': 1, 'price': r['price']}]
        : (r['items'] as List? ?? []).cast<Map<dynamic, dynamic>>();
    final qty = items.fold(0.0, (s, i) => s + num0(i['qty']));
    final small = width < 250;
    final at = created(r);

    String n(dynamic v) => money(v).substring(1);
    Widget centre(String t, {bool bold = false, double? size}) =>
        Text(t, textAlign: TextAlign.center, style: TextStyle(fontWeight: bold ? FontWeight.w800 : null, fontSize: size));
    Widget pair(String a, String b, {bool big = false}) {
      final style = TextStyle(fontWeight: big ? FontWeight.w900 : null, fontSize: big ? 16 : null);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a, style: style),
        const SizedBox(width: 8),
        Expanded(child: Text(b, textAlign: TextAlign.right, style: style)),
      ]);
    }

    Widget line(String name, String q, String rate, String amount, {bool head = false}) {
      final style = TextStyle(fontWeight: head ? FontWeight.w800 : null);
      Widget cell(String t, double w) => SizedBox(width: w, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(t, style: style)));
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(name, style: style)),
          cell(q, small ? 24 : 30),
          cell(rate, small ? 40 : 54),
          cell(amount, small ? 46 : 60),
        ]),
      );
    }

    const rule = Padding(padding: EdgeInsets.symmetric(vertical: 5), child: Text('- - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -', maxLines: 1, softWrap: false, overflow: TextOverflow.clip));

    return Container(
      width: width,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: DefaultTextStyle(
        style: TextStyle(color: Colors.black, fontSize: small ? 11 : 12.5, height: 1.35, fontFamily: 'monospace'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          centre('${r['business_name']}', bold: true, size: 17),
          if (shop != null) centre([shop['address'], shop['locality'], shop['district']].where((x) => '${x ?? ''}'.isNotEmpty).join(', ')),
          if ('${shop?['contact'] ?? ''}'.isNotEmpty) centre('Ph: ${shop!['contact']}'),
          for (final (label, key) in const [('GST/Reg', 'gst_no'), ('FSSAI', 'fssai_no'), ('Drug Lic', 'drug_no')])
            if ('${shop?[key] ?? ''}'.isNotEmpty) centre('$label: ${shop![key]}'),
          rule,
          centre(booking ? 'SERVICE BILL' : 'BILL', bold: true),
          rule,
          pair('Bill No', billNo(r)),
          pair('Date', '${ymd(at)} ${clock(at)}'),
          pair('Type', booking ? 'Service' : (delivery ? 'Home Delivery' : 'Self Pickup')),
          if (booking) pair('Visit', '${r['date']} ${r['time'] ?? ''}'.trim()),
          rule,
          Text('Customer: ${r['customer_name']}'),
          if (phone.isNotEmpty) Text('Phone: $phone'),
          if (address.isNotEmpty) Text('Address: $address'),
          rule,
          line('Item', 'Qty', 'Rate', 'Amt', head: true),
          for (final i in items) line('${i['name']}', '${num0(i['qty']).toInt()}', n(i['price']), n(num0(i['price']) * num0(i['qty']))),
          rule,
          pair('Items: ${items.length}', 'Qty: ${qty.toInt()}'),
          if (!booking && num0(r['delivery_fee']) > 0) ...[
            pair('Subtotal', n(r['subtotal'] ?? num0(r['total']) - num0(r['delivery_fee']))),
            pair('Delivery', n(r['delivery_fee'])),
          ],
          pair('TOTAL', booking ? bookingMoney(r) : money(r['total']), big: true),
          rule,
          centre('Thank you! Visit again'),
          centre('Ordered on SORTED'),
        ]),
      ),
    );
  }
}
