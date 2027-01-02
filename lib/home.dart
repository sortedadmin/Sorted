import 'package:flutter/material.dart';

import 'api.dart';
import 'buyer.dart';
import 'move.dart';
import 'shop.dart';
import 'state.dart';
import 'ui.dart';

// The buyer's home screen. Sizes are in the units of the 852-wide design.

const homeFont = 'SortedHome';

class HomeColors {
  HomeColors(BuildContext c) : dark = Theme.of(c).brightness == Brightness.dark;
  final bool dark;
  Color get bg => dark ? const Color(0xFF0B0C0F) : Colors.white;
  Color get ink => dark ? const Color(0xFFEAFBEF) : const Color(0xFF06452C);
  Color get soft => dark ? const Color(0xFFB7D6C0) : const Color(0xFF24543F);
  Color get green => dark ? const Color(0xFF2FD353) : const Color(0xFF0F9D22);
  Color get tile => dark ? const Color(0xFF11241A) : const Color(0xFFE6F9E6);
  Color get wave => dark ? const Color(0xFF183524) : const Color(0xFFC4F0C4);
  Color get line => dark ? const Color(0xFF22432F) : const Color(0xFFCDEECD);
  Color get card => dark ? const Color(0xFF15171A) : Colors.white;
  Color get cardLine => dark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7);
}

TextStyle _t(double size, Color color, {bool bold = true, double height = 1.15}) =>
    TextStyle(fontFamily: homeFont, fontSize: size, color: color, height: height, fontWeight: bold ? FontWeight.w800 : FontWeight.w500);

/// The top bar shown on the home screen only.
PreferredSizeWidget homeBar(BuildContext context, AppState app, {required VoidCallback onLocation}) {
  final c = HomeColors(context);
  return AppBar(
    backgroundColor: c.bg,
    title: Text('SORTED', style: _t(27, c.ink)),
    actions: [
      InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onLocation,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(30), border: Border.all(color: c.line)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.location_on, size: 17, color: c.ink),
            const SizedBox(width: 4),
            Flexible(child: Text(app.locality.isEmpty ? app.district : app.locality, overflow: TextOverflow.ellipsis, style: _t(13, c.ink))),
            Icon(Icons.keyboard_arrow_down, size: 18, color: c.ink),
          ]),
        ),
      ),
      const SizedBox(width: 4),
      if (app.me != null) Bell(app) else TextButton(onPressed: app.leaveGuest, child: const Text('Log in')),
    ],
  );
}

const _quick = [
  (Icons.restaurant, 'Food &\nRestaurants', 'products', 'Food'),
  (Icons.local_hospital_outlined, 'Healthcare', 'products', 'Pharmacy'),
  (Icons.home, 'Home\nServices', 'services', 'Home Services'),
  (Icons.directions_car, 'Vehicles', 'move', 'Transport'),
  (Icons.school_outlined, 'Tutoring', 'services', 'Education'),
  (Icons.spa_outlined, 'Beauty &\nWellness', 'services', 'Beauty'),
];

class HomeTab extends StatefulWidget {
  const HomeTab(this.app, {super.key});
  final AppState app;
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  bool allCategories = false, allShops = false;
  AppState get app => widget.app;

  Future<void> register() async {
    if (app.me == null) {
      app.wantsShop = true;
      app.leaveGuest();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: const Text('A shop needs its own seller account with a different email. Log out and create one?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Log out')),
        ],
      ),
    );
    if (ok != true) return;
    app.wantsShop = true;
    await app.logout();
    app.leaveGuest();
  }

  void save(String id) {
    if (app.me == null) {
      toast('Please log in or create an account to continue.');
      app.leaveGuest();
      return;
    }
    final saved = app.saved.contains(id);
    saved ? app.saved.remove(id) : app.saved.add(id);
    app.changed();
    toast(saved ? 'Removed from favorites' : 'Added to favorites');
  }

  @override
  Widget build(BuildContext context) {
    final c = HomeColors(context);
    num score(Rec b) => ((b['rating'] as num?) ?? 0) * ((b['reviews_count'] as num?) ?? 0) + (b['premium'] == true ? 1000000 : 0);
    final popular = [...app.nearby]..sort((a, b) => score(b).compareTo(score(a)));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.1,
      child: ColoredBox(
        color: c.bg,
        child: RefreshIndicator(
          onRefresh: app.refresh,
          child: LayoutBuilder(builder: (context, size) {
            final u = size.maxWidth / 852;
            double at(double units, double min) => units * u < min ? min : units * u;
            Widget head(String title, {bool? open, VoidCallback? toggle}) => Padding(
                  padding: EdgeInsets.only(top: 26 * u, bottom: 14 * u),
                  child: Row(children: [
                    Expanded(child: Text(title, style: _t(at(32, 15), c.ink))),
                    if (toggle != null)
                      InkWell(
                        onTap: toggle,
                        child: Text('${open! ? 'Show Less' : 'See All'}  →', style: _t(at(25, 12), c.green)),
                      ),
                  ]),
                );
            Widget big(String type, String title, String text, IconData icon, String image, double imageWidth) => Expanded(
                  child: Material(
                    color: c.tile,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28 * u), side: BorderSide(color: c.line)),
                    child: InkWell(
                      onTap: () => push(context, CategoriesPage(app, type)),
                      child: SizedBox(
                        height: 360 * u,
                        child: Stack(children: [
                          Positioned.fill(child: CustomPaint(painter: _Wave(c.wave))),
                          Positioned(right: type == 'products' ? null : 8 * u, left: type == 'products' ? 46 * u : null, bottom: type == 'products' ? 6 * u : 0,
                              child: Image.asset(image, width: imageWidth * u)),
                          Positioned(
                            left: 28 * u,
                            top: 16 * u,
                            child: Container(
                              width: 105 * u,
                              height: 92 * u,
                              decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [Color(0xFF22B32E), Color(0xFF0D8A1C)]), borderRadius: BorderRadius.circular(20 * u)),
                              child: Icon(icon, color: Colors.white, size: 62 * u),
                            ),
                          ),
                          Positioned(left: 28 * u, right: 78 * u, top: 114 * u, child: FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: Text(title, style: _t(40 * u, c.ink)))),
                          Positioned(left: 28 * u, right: 6 * u, top: 166 * u, child: Text(text, style: _t(at(23, 9.5), c.soft, bold: false))),
                          Positioned(
                            right: 18 * u,
                            top: 112 * u,
                            child: CircleAvatar(radius: 25 * u, backgroundColor: const Color(0xFF8FE68F), child: Icon(Icons.arrow_forward, size: 30 * u, color: const Color(0xFF06452C))),
                          ),
                        ]),
                      ),
                    ),
                  ),
                );
            Widget quick(IconData icon, String label, VoidCallback onTap) => SizedBox(
                  width: (816 - 50) * u / 6,
                  height: at(133, 60),
                  child: Material(
                    color: c.tile,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20 * u), side: BorderSide(color: c.line)),
                    child: InkWell(
                      onTap: onTap,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(icon, color: c.green, size: 52 * u),
                        SizedBox(height: 6 * u),
                        FittedBox(fit: BoxFit.scaleDown, child: Text(label, textAlign: TextAlign.center, style: _t(at(18.5, 8.5), c.ink))),
                      ]),
                    ),
                  ),
                );
            Widget shop(Rec b) {
              final id = '${b['id']}';
              final saved = app.saved.contains(id);
              final cover = b['cover_image'] as String?;
              final reviews = (b['reviews_count'] as num?) ?? 0;
              final locality = '${b['locality'] ?? ''}';
              Widget detail(IconData icon, String text) => Padding(
                    padding: EdgeInsets.fromLTRB(10 * u, 5 * u, 8 * u, 0),
                    child: Row(children: [
                      Icon(icon, size: 22 * u, color: const Color(0xFFF5B301)),
                      SizedBox(width: 7 * u),
                      Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(at(19, 9.5), c.soft, bold: false))),
                    ]),
                  );
              return SizedBox(
                width: (816 - 26) * u / 3,
                child: Material(
                  color: c.card,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20 * u), side: BorderSide(color: c.cardLine)),
                  child: InkWell(
                    onTap: () => push(context, ShopPage(app, id)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                        height: 136 * u,
                        width: double.infinity,
                        child: Stack(fit: StackFit.expand, children: [
                          ColoredBox(color: c.tile, child: Photo(cover, emoji: '${b['cover_emoji'] ?? '🏪'}', radius: 0, height: 136 * u)),
                          Positioned(
                            right: 6 * u,
                            top: 6 * u,
                            child: Semantics(
                              button: true,
                              label: 'Save shop',
                              child: GestureDetector(
                                onTap: () => save(id),
                                child: CircleAvatar(
                                  radius: at(24, 12),
                                  backgroundColor: Colors.white,
                                  child: Icon(saved ? Icons.favorite : Icons.favorite_border, size: at(30, 15), color: saved ? const Color(0xFFE5182B) : const Color(0xFF334155)),
                                ),
                              ),
                            ),
                          ),
                          if (isCertified(b))
                            Positioned(
                              left: 6 * u,
                              bottom: 5 * u,
                              child: Container(
                                padding: EdgeInsets.symmetric(horizontal: 11 * u, vertical: 3 * u),
                                decoration: BoxDecoration(color: const Color(0xFF0F8A1E), borderRadius: BorderRadius.circular(30)),
                                child: Row(children: [
                                  Icon(Icons.check_circle, color: Colors.white, size: at(20, 10)),
                                  SizedBox(width: 5 * u),
                                  Text('Verified', style: _t(at(18, 9), Colors.white)),
                                ]),
                              ),
                            ),
                        ]),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(12 * u, 10 * u, 8 * u, 2 * u),
                        child: Text('${b['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(at(22, 11), c.ink)),
                      ),
                      detail(Icons.location_on, locality.isEmpty ? '${b['district'] ?? ''}' : locality),
                      detail(Icons.star, reviews == 0 ? 'New' : '${b['rating']} ($reviews)'),
                      SizedBox(height: 12 * u),
                    ]),
                  ),
                ),
              );
            }

            final others = <(String, String)>{
              if (allCategories)
                for (final x in app.categories)
                  if (!_quick.any((q) => q.$3 == x['type'] && q.$4 == x['name'])) ('${x['type']}', '${x['name']}'),
            };
            final cards = [for (final b in (allShops ? popular : popular.take(8))) shop(b)];
            return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.fromLTRB(18 * u, 4, 18 * u, 24 * u), children: [
              if (app.loadFailed) Empty('Could not load. Check your connection.', action: 'Try again', onAction: app.refresh),
              Semantics(
                button: true,
                label: 'Support Local. Grow Together.',
                child: GestureDetector(
                  onTap: register,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28 * u),
                    child: Container(
                      height: 336 * u,
                      color: c.tile,
                      child: Stack(clipBehavior: Clip.hardEdge, children: [
                        Positioned(right: -26 * u, bottom: 0, child: Image.asset('assets/home/mascot.png', width: 586 * u, height: 336 * u)),
                        Positioned(
                          left: 25 * u,
                          top: 52 * u,
                          width: 400 * u,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Support Local.\nGrow Together.', style: _t(47 * u, c.ink, height: 1.22))),
                            SizedBox(height: 16 * u),
                            SizedBox(width: 350 * u, child: Text('Start your business on SORTED — no prime location needed!', style: _t(at(25, 10), c.ink, bold: false, height: 1.25))),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 50 * u),
              Row(children: [
                big('products', 'Products', 'Find and buy from\nlocal businesses.', Icons.shopping_cart, 'assets/home/bags.png', 307),
                SizedBox(width: 17 * u),
                big('services', 'Services', 'Find people who\ncan get things done.', Icons.build, 'assets/home/tech.png', 310),
              ]),
              SizedBox(height: 17 * u),
              Material(
                color: const Color(0xFF06452C),
                borderRadius: BorderRadius.circular(28 * u),
                child: InkWell(
                  borderRadius: BorderRadius.circular(28 * u),
                  onTap: () => push(context, MovePage(app)),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 30 * u, vertical: 26 * u),
                    child: Row(children: [
                      Icon(Icons.local_shipping, color: Colors.white, size: 68 * u),
                      SizedBox(width: 26 * u),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('MOVE', style: _t(at(38, 15), Colors.white)),
                          Text('Hire autos, taxis, trucks and JCBs', style: _t(at(22, 10), Colors.white, bold: false, height: 1.35)),
                        ]),
                      ),
                      Icon(Icons.arrow_forward, color: Colors.white, size: 40 * u),
                    ]),
                  ),
                ),
              ),
              head('Quick Access', open: allCategories, toggle: () => setState(() => allCategories = !allCategories)),
              Wrap(spacing: 10 * u, runSpacing: 10 * u, children: [
                for (final (icon, label, type, name) in _quick)
                  quick(icon, label, () => push(context, type == 'move' ? MovePage(app) : CategoryPage(app, type, name))),
                for (final (type, name) in others) quick(Icons.grid_view, name, () => push(context, CategoryPage(app, type, name))),
              ]),
              head('Popular Near You', open: allShops, toggle: popular.length > 3 ? () => setState(() => allShops = !allShops) : null),
              if (popular.isEmpty && !app.loadFailed)
                const Empty('No businesses here yet.')
              else if (allShops)
                Wrap(spacing: 13 * u, runSpacing: 13 * u, children: cards)
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final (i, card) in cards.indexed) ...[if (i > 0) SizedBox(width: 13 * u), card],
                  ]),
                ),
              SizedBox(height: 28 * u),
              Material(
                color: c.tile,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22 * u), side: BorderSide(color: c.line)),
                child: InkWell(
                  onTap: register,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(30 * u, 22 * u, 20 * u, 22 * u),
                    child: Row(children: [
                      Icon(Icons.storefront, color: c.green, size: 68 * u),
                      SizedBox(width: 28 * u),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Get your own verified shop', style: _t(at(26, 11), c.ink)),
                          Text('Register now', style: _t(at(22, 9.5), c.soft, bold: false, height: 1.4)),
                        ]),
                      ),
                      SizedBox(width: 8 * u),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 22 * u, vertical: 18 * u),
                        decoration: BoxDecoration(color: const Color(0xFF06452C), borderRadius: BorderRadius.circular(40)),
                        child: Text('Register Now →', style: _t(at(22, 10), Colors.white)),
                      ),
                    ]),
                  ),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

class _Wave extends CustomPainter {
  _Wave(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    final h = s.height / 2;
    canvas.drawPath(
        Path()
          ..moveTo(0, h + h * .28)
          ..cubicTo(s.width * .25, h + h * .08, s.width * .38, h + h * .6, s.width * .62, h + h * .52)
          ..cubicTo(s.width * .8, h + h * .4, s.width * .9, h + h * .16, s.width, h + h * .04)
          ..lineTo(s.width, s.height)
          ..lineTo(0, s.height)
          ..close(),
        Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Wave old) => old.color != color;
}
