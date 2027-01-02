import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'bill.dart';
import 'booking.dart';
import 'extras.dart';
import 'home.dart';
import 'move.dart';
import 'shop.dart';
import 'state.dart';
import 'tiles.dart';
import 'ui.dart';

class BuyerShell extends StatelessWidget {
  const BuyerShell(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final tab = app.tab.clamp(0, 4);
        final guest = app.me == null;
        return PopScope(
          canPop: tab == 0,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) {
              app.tab = 0;
              app.changed();
            }
          },
          child: Scaffold(
            appBar: tab == 0
                ? homeBar(context, app, onLocation: () => pickLocation(context, app))
                : AppBar(
              title: const Logo(),
              actions: [
                TextButton.icon(
                  onPressed: () => pickLocation(context, app),
                  icon: const Icon(Icons.location_on_outlined, size: 18),
                  label: Text(app.locality.isEmpty ? app.district : app.locality, overflow: TextOverflow.ellipsis),
                ),
                if (!guest) Bell(app) else TextButton(onPressed: app.leaveGuest, child: const Text('Log in')),
              ],
            ),
            body: switch (tab) {
              0 => HomeTab(app),
              1 => SearchTab(app),
              2 => CartTab(app),
              3 => OrdersTab(app),
              _ => ProfileTab(app),
            },
            bottomNavigationBar: Stack(children: [
              NavigationBar(
              backgroundColor: tab == 0 ? HomeColors(context).bg : null,
              indicatorColor: Colors.transparent,
              selectedIndex: tab,
              onDestinationSelected: (i) {
                if (guest && i > 1) {
                  toast('Please log in or create an account to continue.');
                  app.leaveGuest();
                  return;
                }
                app.tab = i;
                app.highlight = null;
                app.changed();
              },
              destinations: [
                NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: accent(context)), label: 'Home'),
                NavigationDestination(icon: const Icon(Icons.search), selectedIcon: Icon(Icons.search, color: accent(context)), label: 'Search'),
                NavigationDestination(
                    icon: Badge(isLabelVisible: app.cartCount > 0, label: Text('${app.cartCount}'), child: const Icon(Icons.shopping_cart_outlined)),
                    label: 'Cart'),
                const NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Orders'),
                NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: accent(context)), label: 'Profile'),
              ],
            ),
              Positioned.fill(
                child: IgnorePointer(
                  child: SafeArea(
                    child: Align(
                      alignment: Alignment(-1 + tab * 0.5, 1),
                      child: FractionallySizedBox(widthFactor: 0.2, child: Center(heightFactor: 1, child: Container(width: 52, height: 3, margin: const EdgeInsets.only(bottom: 5), color: accent(context)))),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        );
      });
}

String ratingText(Rec b) => (b['reviews_count'] ?? 0) == 0 ? 'New' : '${b['rating']}';

class BizRow extends StatelessWidget {
  const BizRow(this.app, this.b, {super.key});
  final AppState app;
  final Rec b;
  @override
  Widget build(BuildContext context) => Panel(
        padding: 10,
        onTap: () => push(context, ShopPage(app, '${b['id']}')),
        child: Row(children: [
          Photo(b['cover_image'] as String?, emoji: '${b['cover_emoji'] ?? '🏪'}', width: 60, height: 60),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Flexible(child: Text('${b['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))), CertTick(b, size: 16)]),
              Text('${b['category']}', style: TextStyle(color: muted(context))),
              Pill('${b['status']}'),
            ]),
          ),
          Text('★ ${ratingText(b)}', style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      );
}

/// Large card with the cover photo shown clearly and the name below it.
class BizTile extends StatelessWidget {
  const BizTile(this.app, this.b, {super.key});
  final AppState app;
  final Rec b;
  @override
  Widget build(BuildContext context) {
    final items = b['items'] as List<Rec>;
    final sub = b['type'] == 'move'
        ? '${liveVehicles(b).length} vehicle type${liveVehicles(b).length == 1 ? '' : 's'} to hire'
        : b['type'] == 'services'
        ? (items.isEmpty ? 'No services yet' : 'From ${money(items.map(priceOf).reduce((a, c) => a < c ? a : c))}')
        : [if (b['delivery_enabled'] == true) 'Delivery', '${b['hours'] ?? ''}'].join(' · ');
    return Panel(
      padding: 0,
      onTap: () => push(context, ShopPage(app, '${b['id']}')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(aspectRatio: 16 / 9, child: Photo(b['cover_image'] as String?, emoji: '${b['cover_emoji'] ?? '🏪'}', radius: 0)),
        ListTile(
          title: Row(children: [Flexible(child: Text('${b['name']}', style: const TextStyle(fontWeight: FontWeight.w800))), CertTick(b, size: 16)]),
          subtitle: Text(sub),
          trailing: Text('★ ${ratingText(b)}', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }
}

class CategoriesPage extends StatelessWidget {
  const CategoriesPage(this.app, this.type, {super.key});
  final AppState app;
  final String type;

  static final _icons = <(RegExp, IconData)>[
    (RegExp('grocer|vegetable|fruit'), Icons.shopping_basket_outlined),
    (RegExp('food|restaurant|baker|cafe|sweet'), Icons.restaurant),
    (RegExp('electronic|mobile'), Icons.smartphone),
    (RegExp('fashion|cloth'), Icons.checkroom),
    (RegExp('pharma|medic|health'), Icons.local_pharmacy_outlined),
    (RegExp('book|stationer'), Icons.menu_book_outlined),
    (RegExp('furnitur|living'), Icons.chair_outlined),
    (RegExp('hardware|carpent'), Icons.hardware_outlined),
    (RegExp('pet'), Icons.pets),
    (RegExp('construct'), Icons.apartment),
    (RegExp('repair|plumb|electric'), Icons.build_outlined),
    (RegExp('beauty|salon'), Icons.spa_outlined),
    (RegExp('educat|tutor'), Icons.school_outlined),
    (RegExp('home'), Icons.home_outlined),
    (RegExp('professional|financ'), Icons.work_outline),
    (RegExp('auto|vehicle'), Icons.directions_car_outlined),
    (RegExp('photo'), Icons.photo_camera_outlined),
  ];

  /// The emoji some category names carry is replaced by the drawn icon.
  static String label(String name) {
    final text = name.replaceAll(RegExp(r'[\u2600-\u27BF\uFE0F]|[\uD800-\uDBFF][\uDC00-\uDFFF]'), '').trim();
    return text.isEmpty ? name : text;
  }

  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final c = HomeColors(context);
        final products = type == 'products';
        final mine = app.nearby.where((b) => b['type'] == type).toList();
        final word = products ? 'shop' : 'provider';
        String count(int n) => n == 0 ? 'Coming soon' : '$n $word${n == 1 ? '' : 's'}';
        final names = <String>{
          for (final x in app.categories)
            if (x['type'] == type) '${x['name']}',
          for (final b in mine) '${b['category']}',
        }.toList();
        int shops(String name) => mine.where((b) => b['category'] == name).length;
        // Categories that have someone in them come first.
        final ordered = [...names.where((n) => shops(n) > 0), ...names.where((n) => shops(n) == 0)];
        final place = app.locality.isEmpty ? app.district : app.locality;
        TextStyle style(double size, Color color, {bool bold = true}) =>
            TextStyle(fontFamily: homeFont, fontSize: size, color: color, height: 1.25, fontWeight: bold ? FontWeight.w800 : FontWeight.w500);
        Widget box(String name) {
          final lower = name.toLowerCase();
          final icon = _icons.where((i) => i.$1.hasMatch(lower)).map((i) => i.$2).firstOrNull ?? Icons.storefront;
          return Material(
            color: c.tile,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.line)),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => push(context, CategoryPage(app, type, name)),
              child: Container(
                constraints: const BoxConstraints(minHeight: 104),
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, size: 28, color: c.green),
                  const SizedBox(height: 10),
                  Text(label(name), style: style(15, c.ink)),
                  Text(count(shops(name)), style: style(12, c.soft, bold: false)),
                ]),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: c.bg,
          appBar: AppBar(backgroundColor: c.bg, title: Text(products ? 'Products' : 'Services', style: style(22, c.ink))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.line)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(products ? 'Shop from your neighbours' : 'Get help from your neighbours', style: style(18, c.ink)),
                    const SizedBox(height: 4),
                    Text(mine.isEmpty ? 'Coming soon to $place' : '${count(mine.length)} in $place', style: style(12, c.soft, bold: false)),
                  ]),
                ),
                const SizedBox(width: 10),
                Icon(products ? Icons.shopping_cart : Icons.build, size: 46, color: c.green),
              ]),
            ),
            for (var i = 0; i < ordered.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: box(ordered[i])),
                    const SizedBox(width: 10),
                    Expanded(child: i + 1 < ordered.length ? box(ordered[i + 1]) : const SizedBox()),
                  ]),
                ),
              ),
          ]),
        );
      });
}

class CategoryPage extends StatelessWidget {
  const CategoryPage(this.app, this.type, this.category, {super.key});
  final AppState app;
  final String type, category;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final list = app.nearby.where((b) => b['type'] == type && b['category'] == category).toList();
        return Scaffold(
          appBar: AppBar(title: Text(category)),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            for (final b in list) BizTile(app, b),
            if (list.isEmpty) const Empty('Nothing in this category yet.'),
          ]),
        );
      });
}

Future<void> book(BuildContext context, AppState app, Rec b, Rec item) async {
  if (b['type'] == 'move') return bookVehicle(context, app, b, item);
  if (app.me == null) {
    toast('Please log in or create an account to continue.');
    app.leaveGuest();
    return;
  }
  if (b['status'] != 'Open') return toast('This provider is closed right now', error: true);
  // Start with the address used last time.
  final previous = app.myBookings.where((k) => '${k['address'] ?? ''}'.isNotEmpty);
  final address = TextEditingController(text: previous.isEmpty ? '' : '${previous.first['address']}');
  final full = await fullDays(app, b['id']);
  if (!context.mounted) return;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => DaySheet(app,
        title: 'Book ${item['name']}',
        action: 'Request Booking',
        full: full,
        address: address,
        send: (date, pref) => app.api.rpc('create_booking',
            {'p_business': b['id'], 'p_service': item['id'], 'p_date': date, 'p_preference': pref, 'p_address': address.text.trim()})),
  );
  if (ok != true) return;
  toast('Booking requested! Your code is in Orders.');
  app.tab = 3;
  app.showServices = true;
  navigator.currentState?.popUntil((r) => r.isFirst);
  app.changed();
  await app.refresh();
}

class QtyBox extends StatelessWidget {
  const QtyBox(this.app, this.b, this.item, {super.key});
  final AppState app;
  final Rec b, item;
  @override
  Widget build(BuildContext context) {
    final q = app.cart['${b['id']}']?['${item['id']}'] ?? 0;
    if (q == 0 && item['stock'] != null && num0(item['stock']) <= 0) return StockAlertButton(app, item);
    if (q == 0) return OutlinedButton(onPressed: () => app.qty(b, item, 1), child: const Text('Add'));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(tooltip: 'Less', onPressed: () => app.qty(b, item, -1), icon: const Icon(Icons.remove_circle_outline)),
      Text('$q', style: const TextStyle(fontWeight: FontWeight.w900)),
      IconButton(tooltip: 'More', onPressed: () => app.qty(b, item, 1), icon: const Icon(Icons.add_circle_outline)),
    ]);
  }
}

class ShopPage extends StatelessWidget {
  const ShopPage(this.app, this.bizId, {super.key});
  final AppState app;
  final String bizId;

  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final b = app.biz(bizId);
        if (b == null) return Scaffold(appBar: AppBar(), body: const Empty('This shop is no longer available.'));
        final move = b['type'] == 'move';
        final items = move ? liveVehicles(b) : b['items'] as List<Rec>;
        final products = b['type'] == 'products';
        final reviews = app.reviews.where((r) => r['business_id'] == bizId && r['item_id'] == null).toList();
        final saved = app.saved.contains(bizId);
        return Theme(
          data: shopTheme(context, b['theme']),
          child: Builder(builder: (context) => Scaffold(
          appBar: AppBar(title: Text('${b['name']}'), actions: [
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => shareShop(b),
            ),
            if (app.me != null && b['owner_id'] != app.me!['id'])
              IconButton(
                tooltip: 'Report',
                icon: const Icon(Icons.flag_outlined),
                onPressed: () => report(context, app, 'Report this shop', 'submit_report', {'p_business': bizId}),
              ),
            if (app.me != null)
              IconButton(
                tooltip: 'Save',
                icon: Icon(saved ? Icons.favorite : Icons.favorite_border, color: saved ? Colors.pinkAccent : null),
                onPressed: () {
                  saved ? app.saved.remove(bizId) : app.saved.add(bizId);
                  app.changed();
                  toast(saved ? 'Removed from favorites' : 'Added to favorites');
                },
              ),
          ]),
          bottomNavigationBar: app.cart[bizId] == null
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton(
                      onPressed: () {
                        app.tab = 2;
                        Navigator.of(context).popUntil((r) => r.isFirst);
                        app.changed();
                      },
                      child: const Text('View Cart'),
                    ),
                  ),
                ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (b['cover_image'] != null) ...[
              GestureDetector(
                onTap: () => viewPhoto(context, '${b['cover_image']}'),
                child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network('${b['cover_image']}', fit: BoxFit.fitWidth, errorBuilder: (_, __, ___) => const SizedBox())),
              ),
              const SizedBox(height: 12),
            ],
            ShopHeader(b, rating: '${ratingText(b)} (${b['reviews_count'] ?? 0})'),
            Heading(move ? 'Vehicles' : (products ? 'Products' : 'Services')),
            if (items.isEmpty) const Empty('Nothing listed yet.'),
            ItemGrid(app, [for (final item in items) (b, item)],
                tagline: '${b['tagline'] ?? ''}'.isEmpty ? 'Thanks for shopping local' : '${b['tagline']}'),
            const SizedBox(height: 10),
            ReviewList(app, bizId, null, reviews),
          ]),
        )));
      });
}

class ReviewList extends StatelessWidget {
  const ReviewList(this.app, this.bizId, this.itemId, this.reviews, {super.key});
  final AppState app;
  final String bizId;
  final String? itemId;
  final List<Rec> reviews;

  Future<void> write(BuildContext context) async {
    var stars = 5;
    final text = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Write a review'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Wrap(children: [
                for (var n = 1; n <= 5; n++)
                  IconButton(onPressed: () => set(() => stars = n), icon: Icon(n <= stars ? Icons.star : Icons.star_border, color: Colors.amber)),
              ]),
              TextField(controller: text, maxLines: 3, decoration: const InputDecoration(hintText: 'Your honest feedback...')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Submit')),
          ],
        ),
      ),
    );
    if (go != true || text.text.trim().isEmpty) return;
    await app.run(() async => app.api.rpc('submit_review', {'p_business': bizId, 'p_item': itemId, 'p_rating': stars, 'p_comment': text.text.trim()}), 'Review submitted!');
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading('Reviews', trailing: app.me == null || app.isOwner ? null : TextButton(onPressed: () => write(context), child: const Text('Write Review'))),
        if (reviews.isEmpty) const Empty('No reviews yet. Be the first!'),
        for (final r in reviews)
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${r['customer_name']}', style: const TextStyle(fontWeight: FontWeight.w800))),
                Text('★' * ((r['rating'] as num?)?.toInt() ?? 0), style: const TextStyle(color: Colors.amber)),
              ]),
              Text('${r['comment']}'),
              if (r['reply'] != null) ReplyBox('${r['reply']}'),
            ]),
          ),
      ]);
}

class ItemPage extends StatelessWidget {
  const ItemPage(this.app, this.bizId, this.itemId, {super.key});
  final AppState app;
  final String bizId, itemId;

  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final b = app.biz(bizId);
        final found = (b?['items'] as List<Rec>? ?? []).where((i) => i['id'] == itemId);
        if (b == null || found.isEmpty) return Scaffold(appBar: AppBar(), body: const Empty('This item is no longer available.'));
        final item = found.first;
        final products = b['type'] == 'products';
        final move = b['type'] == 'move';
        final photos = photosOf(item);
        final reviews = app.reviews.where((r) => r['item_id'] == itemId).toList();
        return Scaffold(
          appBar: AppBar(title: Text('${item['name']}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            AspectRatio(
              aspectRatio: 1,
              child: photos.isEmpty
                  ? Photo(null, emoji: itemEmoji(item), height: 300)
                  : PageView(children: [
                      for (final p in photos) GestureDetector(onTap: () => viewPhoto(context, p), child: Photo(p, fit: BoxFit.contain)),
                    ]),
            ),
            if (photos.length > 1) Center(child: Text('Swipe for ${photos.length} photos', style: TextStyle(color: muted(context), fontSize: 12))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('${item['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
              move
                  ? Text(vehicleRate(item), style: TextStyle(color: accent(context), fontSize: 18, fontWeight: FontWeight.w900))
                  : PriceText(item, size: 18),
            ]),
            Text('at ${b['name']} · ${move ? '${item['kind']} · ${vehicleCount(item)}' : (products ? 'Stock: ${item['stock'] ?? 0}' : '${item['duration'] ?? ''}')}', style: TextStyle(color: muted(context))),
            const SizedBox(height: 12),
            Panel(child: Text('${item['description'] ?? ''}'.isEmpty ? 'No description provided.' : '${item['description']}')),
            products
                ? Panel(child: Row(children: [const Expanded(child: Text('Quantity', style: TextStyle(fontWeight: FontWeight.w800))), QtyBox(app, b, item)]))
                : FilledButton(onPressed: () => book(context, app, b, item), child: Text(move ? 'Book this vehicle' : 'Book This Service')),
            ReviewList(app, bizId, itemId, reviews),
          ]),
        );
      });
}

class SearchTab extends StatefulWidget {
  const SearchTab(this.app, {super.key});
  final AppState app;
  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    bool has(dynamic s) => '${s ?? ''}'.toLowerCase().contains(q);
    final shops = q.isEmpty ? <Rec>[] : app.nearby.where((b) => has(b['name']) || has(b['description']) || has(b['category'])).toList();
    final items = q.isEmpty
        ? <(Rec, Rec)>[]
        : [
            for (final b in app.nearby)
              for (final i in b['items'] as List<Rec>)
                if (has(i['name'])) (b, i)
          ];
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(
        decoration: const InputDecoration(hintText: 'Search items, salons, plumbers...', prefixIcon: Icon(Icons.search)),
        onChanged: (v) => setState(() => q = v.trim().toLowerCase()),
      ),
      const SizedBox(height: 12),
      if (q.isEmpty) const Empty('Type to search.'),
      for (final b in shops) BizRow(app, b),
      if (items.isNotEmpty) ItemGrid(app, items, showShop: true),
      if (q.isNotEmpty && shops.isEmpty && items.isEmpty) Empty('No results for "$q"'),
    ]);
  }
}

class CartTab extends StatefulWidget {
  const CartTab(this.app, {super.key});
  final AppState app;
  @override
  State<CartTab> createState() => _CartTabState();
}

class _CartTabState extends State<CartTab> {
  final address = TextEditingController(), phone = TextEditingController(), notes = TextEditingController();
  bool busy = false;

  bool delivers(Rec b) => b['delivery_enabled'] == true && widget.app.fulfilment['${b['id']}'] == 'delivery';

  Future<void> place(List<Rec> shops) async {
    final app = widget.app;
    if (shops.any(delivers) && (address.text.trim().isEmpty || phone.text.trim().isEmpty)) {
      return toast('Enter delivery address & phone', error: true);
    }
    setState(() => busy = true);
    var placed = 0;
    String? failed;
    // Price, stock and the handover code are all decided by the database.
    for (final b in shops) {
      final id = '${b['id']}';
      try {
        await app.api.rpc('place_order', {
          'p_business': id,
          'p_cart': app.cart[id],
          'p_fulfillment': delivers(b) ? 'delivery' : 'pickup',
          'p_address': delivers(b) ? {'address': address.text.trim(), 'phone': phone.text.trim(), 'notes': notes.text.trim()} : null,
        });
        app.cart.remove(id);
        app.fulfilment.remove(id);
        placed++;
      } catch (e) {
        failed = friendlyError(e);
      }
    }
    if (mounted) setState(() => busy = false);
    if (placed > 0) {
      app.tab = 3;
      app.showServices = false;
    }
    app.changed();
    if (failed != null) {
      toast(failed, error: true);
    } else {
      toast(placed > 1 ? 'Orders placed!' : 'Order placed!');
    }
    await app.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final shops = [for (final id in app.cart.keys) if (app.biz(id) != null) app.biz(id)!];
    if (shops.isEmpty) return const Empty('Cart is empty.');
    var total = 0.0;
    final cards = <Widget>[];
    for (final b in shops) {
      final id = '${b['id']}';
      final items = (b['items'] as List<Rec>).where((i) => app.cart[id]!.containsKey(i['id'])).toList();
      var sub = items.fold(0.0, (s, i) => s + priceOf(i) * app.cart[id]!['${i['id']}']!);
      if (delivers(b)) sub += num0(b['delivery_fee']);
      total += sub;
      cards.add(Panel(
        child: Column(children: [
          InkWell(onTap: () => push(context, ShopPage(app, id)), child: Line('${b['name']} ›', money(sub), bold: true)),
          for (final i in items)
            Row(children: [
              Photo(firstPhoto(i), emoji: itemEmoji(i), width: 44, height: 44, radius: 8),
              const SizedBox(width: 10),
              Expanded(child: Text('${i['name']}\n${money(priceOf(i))} each')),
              QtyBox(app, b, i),
            ]),
          const SizedBox(height: 8),
          if (b['delivery_enabled'] == true)
            SegmentedButton<String>(
              segments: [
                const ButtonSegment(value: 'pickup', label: Text('Self Pickup')),
                ButtonSegment(value: 'delivery', label: Text('Delivery +${money(b['delivery_fee'])}')),
              ],
              selected: {delivers(b) ? 'delivery' : 'pickup'},
              onSelectionChanged: (s) {
                app.fulfilment[id] = s.first;
                app.changed();
              },
            )
          else
            Text('Self-pickup only', style: TextStyle(color: muted(context), fontSize: 12)),
        ]),
      ));
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Heading('My Cart'),
      ...cards,
      if (shops.any(delivers))
        Panel(
          child: Column(children: [
            AddressPicker(app, address: address, phone: phone),
            TextField(controller: address, maxLines: 2, decoration: const InputDecoration(labelText: 'Full Address *')),
            const SizedBox(height: 10),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contact Phone *')),
            const SizedBox(height: 10),
            TextField(controller: notes, decoration: const InputDecoration(labelText: 'Notes')),
          ]),
        ),
      Panel(child: Line('Total', money(total), bold: true)),
      FilledButton(onPressed: busy ? null : () => place(shops), child: Text(busy ? 'Placing Order…' : 'Place Order')),
    ]);
  }
}

/// Large pictures of what was ordered. Tap one to view it full screen.
class OrderItems extends StatelessWidget {
  const OrderItems(this.items, {super.key});
  final List<dynamic> items;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, size) {
        final w = items.length > 1 ? (size.maxWidth - 8) / 2 : size.maxWidth;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final i in items.cast<Map<dynamic, dynamic>>())
            SizedBox(
              width: w,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                GestureDetector(
                  onTap: '${i['image']}'.startsWith('http') ? () => viewPhoto(context, '${i['image']}') : null,
                  child: Photo('${i['image']}', emoji: '${i['image'] ?? '📦'}', width: w, height: w > 200 ? 200 : w),
                ),
                Text('${i['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('Qty ${i['qty']} · ${money(num0(i['price']) * num0(i['qty']))}', style: TextStyle(color: muted(context), fontSize: 12)),
              ]),
            ),
        ]);
      });
}

/// Cancel is offered for two minutes; the database enforces the same limit.
class CancelButton extends StatefulWidget {
  const CancelButton(this.app, this.r, this.booking, {super.key});
  final AppState app;
  final Rec r;
  final bool booking;
  @override
  State<CancelButton> createState() => _CancelButtonState();
}

class _CancelButtonState extends State<CancelButton> {
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final until = created(widget.r).add(cancelWindow);
    final left = until.difference(DateTime.now());
    final open = widget.booking ? const ['Requested', 'Scheduled'] : const ['Pending', 'Preparing'];
    timer?.cancel();
    if (!open.contains(widget.r['status']) || left <= Duration.zero) return const SizedBox();
    timer = Timer(left, () {
      if (mounted) setState(() {});
    });
    final what = widget.booking ? 'booking' : 'order';
    return TextButton(
      onPressed: () async {
        if (!await confirm(context, 'Cancel this $what?', yes: 'Cancel it')) return;
        await widget.app.run(() async => widget.app.api.rpc('cancel_my_$what', {'p_id': widget.r['id']}), 'Your $what was cancelled');
      },
      child: Text('Cancel $what (until ${clock(until)})', style: const TextStyle(color: Color(0xFFF43F5E))),
    );
  }
}

class CodeBox extends StatelessWidget {
  const CodeBox(this.label, this.code, {super.key});
  final String label, code;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: green.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: accent(context), fontSize: 11, fontWeight: FontWeight.w800)),
          Text(code, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 6)),
        ]),
      );
}

class OrderSwitch extends StatelessWidget {
  const OrderSwitch(this.app, {super.key, this.newProducts = 0, this.newServices = 0});
  final AppState app;
  final int newProducts, newServices;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(newProducts > 0 ? 'Products ($newProducts)' : 'Products')),
            ButtonSegment(value: true, label: Text(newServices > 0 ? 'Services ($newServices)' : 'Services')),
          ],
          selected: {app.showServices},
          onSelectionChanged: (s) {
            app.showServices = s.first;
            app.changed();
          },
        ),
      );
}

class OrdersTab extends StatelessWidget {
  const OrdersTab(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final services = app.showServices;
    final list = services ? app.myBookings : app.myOrders;
    // A tapped notification puts its order first.
    final sorted = [...list.where((r) => r['id'] == app.highlight), ...list.where((r) => r['id'] != app.highlight)];
    return RefreshIndicator(
      onRefresh: app.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Heading('My Orders'),
        OrderSwitch(app),
        if (sorted.isEmpty) Empty(services ? 'No bookings yet.' : 'No orders yet.'),
        for (final r in sorted) BuyerCard(app, r, services, key: ValueKey('${r['id']}-${r['id'] == app.highlight}')),
      ]),
    );
  }
}

/// Closed, it shows the essentials. Tap for items, code and address.
class BuyerCard extends StatefulWidget {
  const BuyerCard(this.app, this.r, this.booking, {super.key});
  final AppState app;
  final Rec r;
  final bool booking;
  @override
  State<BuyerCard> createState() => _BuyerCardState();
}

class _BuyerCardState extends State<BuyerCard> {
  late bool open = widget.r['id'] == widget.app.highlight;

  @override
  Widget build(BuildContext context) {
    final app = widget.app, r = widget.r, booking = widget.booking;
    final count = (r['items'] as List?)?.length ?? 0;
    return Panel(
      highlighted: r['id'] == app.highlight,
      onTap: () => setState(() => open = !open),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text('${r['business_name']}', style: const TextStyle(fontWeight: FontWeight.w900))),
          Pill('${r['status']}'),
          Icon(open ? Icons.expand_less : Icons.expand_more),
        ]),
        if (booking)
          Line('${r['service_name']}\n${whenText(r)}', bookingMoney(r), bold: true)
        else
          Line('${ymd(created(r))} · $count item${count == 1 ? '' : 's'}', money(r['total']), bold: true),
        if (open) ...[
          const Divider(),
          if (booking) ...[
            if ('${r['address'] ?? ''}'.isNotEmpty) Line('Address', '${r['address']}'),
            if (r['start_at'] != null) Line('Duration', '${r['duration'] ?? ''}'),
            if ('${r['drop_address'] ?? ''}'.isNotEmpty) Line('Drop', '${r['drop_address']}'),
            if (r['start_at'] != null && r['status'] == 'Scheduled')
              Text('✓ Booking confirmed: the owner accepted', style: TextStyle(color: accent(context), fontWeight: FontWeight.w800, fontSize: 12)),
            if (r['new_date'] != null) Line('Waiting for', 'the provider to accept ${r['new_date']}'),
            if (r['status'] == 'Scheduled' && r['time_by_seller'] == true && (slotAt(r['date'], r['time'])?.isAfter(DateTime.now()) ?? false))
              TextButton.icon(
                icon: const Icon(Icons.event_busy_outlined, size: 18),
                label: const Text("This time doesn't suit me"),
                onPressed: () async {
                  if (!await confirm(context, 'Cancel this booking because ${r['time']} does not suit you?', yes: 'Cancel booking')) return;
                  await app.run(() async => app.api.rpc('decline_time', {'p_id': r['id']}), 'Booking cancelled');
                },
              ),
            if (r['start_at'] == null && const ['Requested', 'Scheduled'].contains(r['status']))
              OutlinedButton.icon(
                  onPressed: () => reschedule(context, app, r), icon: const Icon(Icons.schedule, size: 18), label: const Text('Change date')),
          ] else ...[
            Line('Type', r['fulfillment'] == 'delivery' ? 'Delivery' : 'Pickup'),
            OrderItems(r['items'] as List? ?? const []),
            if (num0(r['delivery_fee']) > 0) Line('Delivery fee', money(r['delivery_fee'])),
          ],
          if (app.codes[r['id']] != null)
            CodeBox(booking ? 'SHOW TO PROVIDER' : (r['fulfillment'] == 'delivery' ? 'SHOW AT DOORSTEP' : 'SHOW TO MERCHANT'), app.codes[r['id']]!),
          if ('${r['decline_reason'] ?? ''}'.isNotEmpty) Line('Declined', '${r['decline_reason']}'),
          ContactRow(app.biz('${r['business_id']}')?['contact'], directions: app.biz('${r['business_id']}')),
          if (!booking)
            FilledButton.icon(onPressed: () => app.orderAgain(r), icon: const Icon(Icons.replay, size: 18), label: const Text('Order again')),
          TextButton.icon(
              onPressed: () => push(context, BillPage(app, r, booking)), icon: const Icon(Icons.receipt_long_outlined, size: 18), label: const Text('View Bill')),
        ],
        CancelButton(app, r, booking),
      ]),
    );
  }
}

class ProfileTab extends StatelessWidget {
  const ProfileTab(this.app, {super.key});
  final AppState app;
  @override
  Widget build(BuildContext context) => AccountSection(app, 'Customer', extra: [
        Row(children: [
          Expanded(
            child: Panel(
              onTap: () {
                app.tab = 3;
                app.changed();
              },
              child: Line('My Orders', '${app.myOrders.length + app.myBookings.length}', bold: true),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Panel(onTap: () => push(context, SavedPage(app)), child: Line('Saved', '${app.saved.length}', bold: true))),
        ]),
        Panel(onTap: () => push(context, AddressesPage(app)), child: Line('Saved addresses', '${app.addresses.length}', bold: true)),
      ]);
}

class SavedPage extends StatelessWidget {
  const SavedPage(this.app, {super.key});
  final AppState app;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final list = app.businesses.where((b) => app.saved.contains(b['id'])).toList();
        final items = [
          for (final b in app.businesses)
            if (approvalOf(b) == 'approved')
              for (final i in b['items'] as List<Rec>)
                if (app.saved.contains(i['id'])) (b, i)
        ];
        return Scaffold(
          appBar: AppBar(title: const Text('Saved')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (list.isEmpty && items.isEmpty) const Empty('Nothing saved yet.'),
            for (final b in list) BizRow(app, b),
            if (items.isNotEmpty) ...[const Heading('Items'), ItemGrid(app, items, showShop: true)],
          ]),
        );
      });
}
