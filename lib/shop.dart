import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'extras.dart';
import 'move.dart';
import 'state.dart';
import 'ui.dart';

// The shop's own look, its papers and the Sorted Certified tick.

/// Key: name, colour on dark, colour on light.
const shopColors = <String, (String, Color, Color)>{
  'green': ('Green', green, Color(0xFF047857)),
  'pink': ('Pink', Color(0xFFED93B1), Color(0xFF993556)),
  'blue': ('Blue', Color(0xFF85B7EB), Color(0xFF185FA5)),
  'purple': ('Purple', Color(0xFFAFA9EC), Color(0xFF534AB7)),
  'orange': ('Orange', Color(0xFFEF9F27), Color(0xFF854F0B)),
  'red': ('Red', Color(0xFFF09595), Color(0xFFA32D2D)),
  'teal': ('Teal', Color(0xFF5DCAA5), Color(0xFF0F6E56)),
};

/// The app theme with the shop's colour. Green shops keep the normal one.
ThemeData shopTheme(BuildContext context, Object? key) {
  final base = Theme.of(context);
  final c = shopColors['$key'];
  if (c == null || key == 'green') return base;
  final dark = base.brightness == Brightness.dark;
  final color = dark ? c.$2 : c.$3;
  final on = dark ? Colors.black : Colors.white;
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(primary: color, onPrimary: on, secondaryContainer: color.withValues(alpha: 0.22), onSecondaryContainer: base.colorScheme.onSurface),
    filledButtonTheme: FilledButtonThemeData(style: base.filledButtonTheme.style?.copyWith(backgroundColor: WidgetStatePropertyAll(color), foregroundColor: WidgetStatePropertyAll(on))),
  );
}

final _food = RegExp('food|grocer|baker|restaurant|vegetable|fruit|sweet|dairy|meat|fish|cafe|cater|biryani|biriyani|tiffin|snack', caseSensitive: false);
final _medicine = RegExp('pharma|medic|chemist|drug', caseSensitive: false);

/// (document, column, label) for each paper this kind of shop needs.
List<(String, String, String)> docFields(String type, String category) => [
      if (_food.hasMatch(category)) ('fssai', 'fssai_no', 'FSSAI licence number (14 digits)'),
      if (type == 'products' && _medicine.hasMatch(category)) ('drug', 'drug_no', 'Drug licence number'),
      if (type == 'products') ('gst', 'gst_no', 'GSTIN, GST enrolment or Udyam number'),
    ];

bool _past(Object? date) => date == null || '$date'.compareTo(ymd(DateTime.now())) < 0;

/// What buyers cannot see the shop without. GST/Udyam has until the shop's deadline.
List<String> missingDocs(Rec b) => [
      for (final (kind, key, label) in docFields('${b['type']}', '${b['category']}'))
        if ('${b[key] ?? ''}'.isEmpty && (kind != 'gst' || _past(b['docs_deadline']))) label,
    ];

bool isCertified(Rec b) => b['certified_until'] != null && !_past(b['certified_until']);

class CertTick extends StatelessWidget {
  const CertTick(this.b, {super.key, this.size = 20});
  final Rec b;
  final double size;
  @override
  Widget build(BuildContext context) => !isCertified(b)
      ? const SizedBox.shrink()
      : IconButton(
          tooltip: 'Sorted Certified',
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.only(left: 4),
          constraints: const BoxConstraints(),
          icon: Icon(Icons.verified, color: const Color(0xFF1D9BF0), size: size),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Sorted Certified'),
              content: const Text('Documents checked by SORTED. This is a paid membership.'),
              actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
            ),
          ),
        );
}

/// One small card: name and rating, opening line, registration numbers, then the address with Call, WhatsApp and Directions.
class ShopHeader extends StatelessWidget {
  const ShopHeader(this.b, {super.key, required this.rating});
  final Rec b;
  final String rating;
  @override
  Widget build(BuildContext context) {
    final small = TextStyle(color: muted(context), fontSize: 12);
    final d = phoneDigits(b['contact']);
    final way = directionsUrl(b);
    final address = '${b['address'] ?? ''}';
    final place = address.isNotEmpty ? address : [b['locality'], b['district']].where((x) => '${x ?? ''}'.isNotEmpty).join(', ');
    final logo = '${b['logo_image'] ?? ''}';
    final photo = '${b['seller_photo'] ?? ''}';
    final open = b['status'] == 'Open';
    final line = [
      if ('${b['hours'] ?? ''}'.isNotEmpty) '${b['hours']}',
      if (b['type'] == 'products') b['delivery_enabled'] == true ? 'Delivery +${money(b['delivery_fee'])}' : 'Self-pickup',
      if (b['type'] == 'move') 'With driver',
    ];
    final gst = '${b['gst_no'] ?? ''}';
    final numbers = [
      if (gst.isNotEmpty) '${RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z0-9]{3}$').hasMatch(gst) ? 'GSTIN' : 'Reg. no.'} $gst',
      if ('${b['fssai_no'] ?? ''}'.isNotEmpty) 'FSSAI ${b['fssai_no']}',
      if ('${b['drug_no'] ?? ''}'.isNotEmpty) 'Drug licence ${b['drug_no']}',
    ];
    Widget round(IconData icon, String label, String url) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: IconButton(
            tooltip: label,
            icon: Icon(icon, size: 18),
            style: IconButton.styleFrom(
                backgroundColor: accent(context).withValues(alpha: 0.14), foregroundColor: accent(context), fixedSize: const Size(36, 36), minimumSize: const Size(36, 36), padding: EdgeInsets.zero),
            onPressed: () => openOutside(url),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Panel(
        padding: 12,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (logo.isNotEmpty) ...[Photo(logo, width: 48, height: 48, radius: 24), const SizedBox(width: 10)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Row(children: [
                      Flexible(child: Text('${b['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
                      CertTick(b),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                    decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(20)),
                    child: Text('★ $rating', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ]),
                if ('${b['description'] ?? ''}'.isNotEmpty) Text('${b['description']}', style: small),
              ]),
            ),
          ]),
          const SizedBox(height: 5),
          Text.rich(TextSpan(children: [
            TextSpan(text: '● ${b['status']}', style: TextStyle(color: open ? accent(context) : const Color(0xFFF43F5E), fontWeight: FontWeight.w800)),
            for (final part in line) TextSpan(text: ' · $part'),
          ]), style: const TextStyle(fontSize: 12)),
          if (b['type'] == 'move') Text('Serves: ${areasOf(b).map(areaLabel).join(', ')}', style: small),
          if (numbers.isNotEmpty) Text(numbers.join(' · '), style: TextStyle(color: muted(context), fontSize: 11)),
          const Divider(height: 14),
          Row(children: [
            Expanded(
              child: InkWell(
                onTap: way == null ? null : () => openOutside(way),
                child: Row(children: [
                  Icon(Icons.place_outlined, size: 17, color: accent(context)),
                  const SizedBox(width: 5),
                  Expanded(child: Text(way == null ? place : '$place ›', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
            if (d != null) round(Icons.call_outlined, 'Call', 'tel:+$d'),
            if (d != null) round(Icons.chat_outlined, 'WhatsApp', 'https://wa.me/$d'),
            if (way != null) round(Icons.near_me_outlined, 'Directions', way),
          ]),
        ]),
      ),
      if (photo.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [Photo(photo, width: 40, height: 40, radius: 20), const SizedBox(width: 8), Text('Meet the seller', style: small)]),
        ),
    ]);
  }
}

class TaglineTile extends StatelessWidget {
  const TaglineTile(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        height: 200,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: accent(context).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.card_giftcard, color: accent(context), size: 28),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(color: accent(context), fontSize: 17, fontFamily: 'serif')),
        ]),
      );
}

/// Takes a photo of a paper or of the seller. Tests replace this.
Future<Uint8List?> Function(ImageSource) docPicker = (source) async {
  final f = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80, preferredCameraDevice: CameraDevice.front);
  return f == null ? null : await f.readAsBytes();
};

class DocsBanner extends StatelessWidget {
  const DocsBanner(this.b, {super.key, required this.onAdd});
  final Rec b;
  final VoidCallback onAdd;
  @override
  Widget build(BuildContext context) {
    final need = [for (final (_, key, label) in docFields('${b['type']}', '${b['category']}')) if ('${b[key] ?? ''}'.isEmpty) label];
    if (need.isEmpty) return const SizedBox.shrink();
    final hidden = missingDocs(b).isNotEmpty;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${hidden ? 'Buyers cannot see' : 'Documents needed for'} ${b['name']}',
            style: TextStyle(fontWeight: FontWeight.w900, color: hidden ? const Color(0xFFF43F5E) : Colors.amber.shade700)),
        Text('Add: ${need.join(', ')}${hidden ? '' : ' by ${b['docs_deadline']}'}.'),
        const SizedBox(height: 8),
        FilledButton(onPressed: onAdd, child: const Text('Add now')),
      ]),
    );
  }
}
