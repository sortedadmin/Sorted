import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'bill.dart';
import 'extras.dart';
import 'state.dart';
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
            appBar: AppBar(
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
            bottomNavigationBar: NavigationBar(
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
                const NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
                const NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
                NavigationDestination(
                    icon: Badge(isLabelVisible: app.cartCount > 0, label: Text('${app.cartCount}'), child: const Icon(Icons.shopping_bag_outlined)),
                    label: 'Cart'),
                const NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Orders'),
                const NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
              ],
            ),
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
              Text('${b['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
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
    final sub = b['type'] == 'services'
        ? (items.isEmpty ? 'No services yet' : 'From ${money(items.map(priceOf).reduce((a, c) => a < c ? a : c))}')
        : [if (b['delivery_enabled'] == true) 'Delivery', '${b['hours'] ?? ''}'].join(' · ');
    return Panel(
      padding: 0,
      onTap: () => push(context, ShopPage(app, '${b['id']}')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(aspectRatio: 16 / 9, child: Photo(b['cover_image'] as String?, emoji: '${b['cover_emoji'] ?? '🏪'}', radius: 0)),
        ListTile(
          title: Text('${b['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(sub),
          trailing: Text('★ ${ratingText(b)}', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final near = app.nearby;
    final featured = near.where((b) => b['premium'] == true).toList();
    Widget explore(String type, String label, String sub, IconData icon) => Expanded(
          child: Panel(
            onTap: () => push(context, CategoriesPage(app, type)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: accent(context), size: 30),
              const SizedBox(height: 10),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w900)),
              Text(sub, style: TextStyle(color: muted(context), fontSize: 12)),
            ]),
          ),
        );
    return RefreshIndicator(
      onRefresh: app.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (app.loadFailed) Empty('Could not load. Check your connection.', action: 'Try again', onAction: app.refresh),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(color: green, borderRadius: BorderRadius.circular(20)),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your Neighborhood Sorted.', style: TextStyle(color: Colors.black, fontSize: 22, fontWeight: FontWeight.w900)),
            SizedBox(height: 6),
            Text('Reserve goods for pickup or delivery. Book local service professionals.', style: TextStyle(color: Colors.black87)),
          ]),
        ),
        const Heading('Explore'),
        Row(children: [
          explore('products', 'PRODUCTS', 'Reserve for pickup/delivery', Icons.shopping_bag_outlined),
          const SizedBox(width: 12),
          explore('services', 'SERVICES', 'Book local professionals', Icons.work_outline),
        ]),
        if (featured.isNotEmpty) ...[const Heading('Featured'), for (final b in featured) BizTile(app, b)],
        if (near.isNotEmpty) Heading('Businesses near ${app.locality.isEmpty ? app.district : app.locality}'),
        for (final b in near) BizRow(app, b),
        if (near.isEmpty && !app.loadFailed) const Empty('No businesses here yet.'),
      ]),
    );
  }
}

class CategoriesPage extends StatelessWidget {
  const CategoriesPage(this.app, this.type, {super.key});
  final AppState app;
  final String type;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final names = <String>{
          for (final c in app.categories)
            if (c['type'] == type) '${c['name']}',
          for (final b in app.nearby)
            if (b['type'] == type) '${b['category']}',
        }.toList();
        return Scaffold(
          appBar: AppBar(title: Text(type == 'products' ? 'Products' : 'Services')),
          body: GridView.count(padding: const EdgeInsets.all(16), crossAxisCount: 2, childAspectRatio: 2.0, crossAxisSpacing: 12, children: [
            for (final name in names)
              Panel(
                onTap: () => push(context, CategoryPage(app, type, name)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${app.nearby.where((b) => b['type'] == type && b['category'] == name).length} ${type == 'products' ? 'Shops' : 'Providers'}',
                      style: TextStyle(color: muted(context), fontSize: 12)),
                ]),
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
  if (app.me == null) {
    toast('Please log in or create an account to continue.');
    app.leaveGuest();
    return;
  }
  if (b['status'] != 'Open') return toast('This provider is closed right now', error: true);
  var date = DateTime.now().add(const Duration(days: 1));
  var time = '10:30 AM';
  // Start with the address used last time.
  final previous = app.myBookings.where((k) => '${k['address'] ?? ''}'.isNotEmpty);
  final address = TextEditingController(text: previous.isEmpty ? '' : '${previous.first['address']}');
  final go = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(c).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Heading('Book ${item['name']}'),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(ymd(date)),
              onPressed: () async {
                final d = await showDatePicker(context: c, initialDate: date, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 90)));
                if (d != null) set(() => date = d);
              },
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final s in slots) ChoiceChip(label: Text(s), selected: s == time, onSelected: (_) => set(() => time = s)),
            ]),
            const SizedBox(height: 12),
            AddressPicker(app, address: address),
            TextField(controller: address, maxLines: 2, maxLength: 300, decoration: const InputDecoration(labelText: 'Address where the service is needed *')),
            FilledButton(
              onPressed: () => address.text.trim().isEmpty ? toast('Enter the address where the service is needed', error: true) : Navigator.pop(c, true),
              child: const Text('Request Booking'),
            ),
          ]),
        ),
      ),
    ),
  );
  if (go != true) return;
  final ok = await app.run(
      () async => app.api.rpc('create_booking', {'p_business': b['id'], 'p_service': item['id'], 'p_date': ymd(date), 'p_time': time, 'p_address': address.text.trim()}),
      'Booking requested! Your code is in Orders.');
  if (ok) {
    app.tab = 3;
    app.showServices = true;
    navigator.currentState?.popUntil((r) => r.isFirst);
    app.changed();
  }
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
        final items = b['items'] as List<Rec>;
        final products = b['type'] == 'products';
        final reviews = app.reviews.where((r) => r['business_id'] == bizId && r['item_id'] == null).toList();
        final saved = app.saved.contains(bizId);
        return Scaffold(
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
            Row(children: [
              Expanded(child: Text('${b['name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
              Pill('${b['status']}'),
            ]),
            if ('${b['description'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${b['description']}')),
            const SizedBox(height: 8),
            Panel(
              child: Column(children: [
                Line('Rating', '★ ${ratingText(b)} (${b['reviews_count'] ?? 0})'),
                Line('Hours', '${b['hours'] ?? '—'}'),
                Line('Address', [b['address'], b['locality'], b['district']].where((x) => '${x ?? ''}'.isNotEmpty).join(', ')),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: '${b['contact'] ?? ''}'));
                    toast('Phone number copied');
                  },
                  child: Line('Phone (tap to copy)', '${b['contact'] ?? '—'}'),
                ),
                ContactRow(b['contact'], directions: b),
              ]),
            ),
            Heading(products ? 'Products' : 'Services'),
            if (items.isEmpty) const Empty('Nothing listed yet.'),
            for (final item in items)
              Panel(
                padding: 10,
                onTap: () => push(context, ItemPage(app, bizId, '${item['id']}')),
                child: Row(children: [
                  Photo(firstPhoto(item), emoji: itemEmoji(item), width: 72, height: 72),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${item['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      PriceText(item),
                      Text(products ? 'Stock: ${item['stock'] ?? 0}' : '${item['duration'] ?? ''}', style: TextStyle(color: muted(context), fontSize: 12)),
                    ]),
                  ),
                  products ? QtyBox(app, b, item) : OutlinedButton(onPressed: () => book(context, app, b, item), child: const Text('Book')),
                ]),
              ),
            ReviewList(app, bizId, null, reviews),
          ]),
        );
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
              PriceText(item, size: 18),
            ]),
            Text('at ${b['name']} · ${products ? 'Stock: ${item['stock'] ?? 0}' : '${item['duration'] ?? ''}'}', style: TextStyle(color: muted(context))),
            const SizedBox(height: 12),
            Panel(child: Text('${item['description'] ?? ''}'.isEmpty ? 'No description provided.' : '${item['description']}')),
            products
                ? Panel(child: Row(children: [const Expanded(child: Text('Quantity', style: TextStyle(fontWeight: FontWeight.w800))), QtyBox(app, b, item)]))
                : FilledButton(onPressed: () => book(context, app, b, item), child: const Text('Book This Service')),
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
      for (final (b, i) in items)
        Panel(
          padding: 10,
          onTap: () => push(context, ItemPage(app, '${b['id']}', '${i['id']}')),
          child: Row(children: [
            Photo(firstPhoto(i), emoji: itemEmoji(i), width: 48, height: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${b['name']}', style: TextStyle(color: muted(context))),
              ]),
            ),
            PriceText(i),
          ]),
        ),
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
          Line('${r['service_name']}\n${r['date']} ${r['time']}', money(r['price']), bold: true)
        else
          Line('${ymd(created(r))} · $count item${count == 1 ? '' : 's'}', money(r['total']), bold: true),
        if (open) ...[
          const Divider(),
          if (booking) ...[
            if ('${r['address'] ?? ''}'.isNotEmpty) Line('Address', '${r['address']}'),
            if (r['new_date'] != null) Line('Waiting for', 'the provider to accept ${r['new_date']} ${r['new_time']}'),
            if (const ['Requested', 'Scheduled'].contains(r['status']))
              OutlinedButton.icon(
                  onPressed: () => reschedule(context, app, r), icon: const Icon(Icons.schedule, size: 18), label: const Text('Change date or time')),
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
        return Scaffold(
          appBar: AppBar(title: const Text('Saved')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (list.isEmpty) const Empty('Nothing saved yet.'),
            for (final b in list) BizRow(app, b),
          ]),
        );
      });
}
