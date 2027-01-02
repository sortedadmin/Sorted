import 'package:flutter/material.dart';

import 'api.dart';
import 'buyer.dart';
import 'extras.dart';
import 'move.dart';
import 'shop.dart';
import 'state.dart';
import 'ui.dart';

/// Saved items and shops share one list, kept on this phone.
void toggleSaved(AppState app, String id) {
  if (app.me == null) {
    toast('Please log in or create an account to continue.');
    app.leaveGuest();
    return;
  }
  final on = app.saved.contains(id);
  on ? app.saved.remove(id) : app.saved.add(id);
  app.changed();
  toast(on ? 'Removed from favorites' : 'Added to favorites');
}

class SaveHeart extends StatelessWidget {
  const SaveHeart(this.app, this.id, {super.key});
  final AppState app;
  final String id;
  @override
  Widget build(BuildContext context) {
    final on = app.saved.contains(id);
    return Material(
      color: Colors.black45,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: on ? 'Unsave item' : 'Save item',
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 32, height: 32),
        padding: EdgeInsets.zero,
        iconSize: 18,
        color: on ? Colors.pinkAccent : Colors.white,
        icon: Icon(on ? Icons.favorite : Icons.favorite_border),
        onPressed: () => toggleSaved(app, id),
      ),
    );
  }
}

/// Two compact tiles to a row. Each entry is a shop and one of its items.
class ItemGrid extends StatelessWidget {
  const ItemGrid(this.app, this.entries, {super.key, this.showShop = false, this.tagline});
  final String? tagline; // shown beside an odd last tile
  final AppState app;
  final List<(Rec, Rec)> entries;
  final bool showShop;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = (box.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final (b, i) in entries) SizedBox(width: width, child: ItemTile(app, b, i, showShop: showShop)),
          if (tagline != null && entries.length.isOdd) SizedBox(width: width, child: TaglineTile(tagline!)),
        ]);
      });
}

class ItemTile extends StatelessWidget {
  const ItemTile(this.app, this.b, this.item, {super.key, this.showShop = false});
  final AppState app;
  final Rec b, item;
  final bool showShop;

  @override
  Widget build(BuildContext context) {
    final products = b['type'] == 'products';
    final move = b['type'] == 'move';
    final stars = [for (final r in app.reviews) if (r['item_id'] == item['id']) num0(r['rating'])];
    final price = num0(item['price']);
    final off = item['offer_price'] == null || price <= 0 ? 0 : ((price - num0(item['offer_price'])) * 100 / price).round();
    final small = TextStyle(color: muted(context), fontSize: 11);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => push(context, ItemPage(app, '${b['id']}', '${item['id']}')),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(
            aspectRatio: 1.15,
            child: Stack(fit: StackFit.expand, children: [
              Photo(firstPhoto(item), emoji: move ? '🚚' : itemEmoji(item), height: 110, radius: 0),
              Positioned(top: 4, right: 4, child: SaveHeart(app, '${item['id']}')),
              if (stars.isNotEmpty)
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                    child: Text('★ ${(stars.reduce((a, c) => a + c) / stars.length).toStringAsFixed(1)}',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${item['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(children: [
                  Text(money(priceOf(item)), style: TextStyle(color: accent(context), fontWeight: FontWeight.w900, fontSize: 15)),
                  if (move) Text(' / ${item['unit']}', style: small),
                  if (off > 0) ...[
                    const SizedBox(width: 5),
                    Text(money(item['price']), style: small.copyWith(decoration: TextDecoration.lineThrough)),
                    const SizedBox(width: 5),
                    Text('$off% off', style: TextStyle(color: Colors.amber.shade700, fontSize: 11, fontWeight: FontWeight.w900)),
                  ],
                ]),
              ),
              if (showShop) Text('${b['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
              if (!products) Text(move ? '${item['kind']} · ${vehicleCount(item)}' : '${item['duration'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
              const SizedBox(height: 6),
              SizedBox(
                height: 34,
                child: products ? TileCart(app, b, item) : FilledButton.tonal(onPressed: () => book(context, app, b, item), child: const Text('Book')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Add, the quantity stepper, or a back-in-stock alert, sized for a tile.
class TileCart extends StatelessWidget {
  const TileCart(this.app, this.b, this.item, {super.key});
  final AppState app;
  final Rec b, item;
  @override
  Widget build(BuildContext context) {
    final q = app.cart['${b['id']}']?['${item['id']}'] ?? 0;
    if (q == 0 && item['stock'] != null && num0(item['stock']) <= 0) return FittedBox(child: StockAlertButton(app, item));
    if (q == 0) return FilledButton.tonal(onPressed: () => app.qty(b, item, 1), child: const Text('Add'));
    Widget step(String label, IconData icon, int by) => IconButton(
          tooltip: label,
          padding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 34, height: 34),
          onPressed: () => app.qty(b, item, by),
          icon: Icon(icon, size: 22),
        );
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      step('Less', Icons.remove_circle_outline, -1),
      Text('$q', style: const TextStyle(fontWeight: FontWeight.w900)),
      step('More', Icons.add_circle_outline, 1),
    ]);
  }
}
