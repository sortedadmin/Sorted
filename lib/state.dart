import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'move.dart';

final messenger = GlobalKey<ScaffoldMessengerState>();
final navigator = GlobalKey<NavigatorState>();

void toast(String text, {bool error = false}) {
  messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
      backgroundColor: error ? const Color(0xFFBE123C) : null,
      duration: const Duration(seconds: 3),
    ));
}

const orderDone = ['Picked Up', 'Delivered'];
const cancelWindow = Duration(minutes: 2);

double num0(dynamic v) => v == null ? 0 : double.tryParse('$v') ?? 0;
String money(dynamic v) {
  final n = num0(v);
  return '₹${n == n.roundToDouble() ? n.round() : n.toStringAsFixed(2)}';
}

DateTime created(Rec r) => DateTime.tryParse('${r['created_at']}')?.toLocal() ?? DateTime.now();
String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String clock(DateTime d) =>
    '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
String newId() => List.generate(10, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[Random.secure().nextInt(36)]).join();

/// What the buyer pays: the offer price when there is one.
double priceOf(Rec item) => num0(item['offer_price'] ?? item['price']);

/// Shops saved before approvals existed count as approved.
String approvalOf(Rec b) => '${b['approval'] ?? 'approved'}';

String friendlyError(Object e) {
  final m = e.toString();
  String code = '';
  try {
    code = '${(e as dynamic).code ?? ''}';
  } catch (_) {}
  bool has(String s) => m.contains(s) || code.contains(s);
  if (has('BLOCKED')) return 'Your account has been blocked. Contact SORTED support.';
  if (has('SHOP_NOT_AVAILABLE')) return 'This shop is not available right now.';
  if (has('NOT_AVAILABLE')) return 'Not available, choose another time.';
  if (has('ADDRESS_REQUIRED')) return 'Enter the pickup point or work site.';
  if (has('TOO_FAR')) return 'Choose a date within the next 6 months.';
  if (has('BAD_DURATION')) return 'Choose between 1 hour and 30 days.';
  if (has('TOO_MANY')) return 'You have sent too many reports today. Try again tomorrow.';
  if (has('SAME_SLOT')) return 'That is already the booked date.';
  if (has('DAY_FULL')) return 'That day is fully booked. Pick another date.';
  if (has('ALREADY_ASKED')) return 'You have already asked for this service that day.';
  if (has('TIME_REQUIRED')) return 'Choose an arrival time.';
  if (has('PAST_DATE')) return 'Choose a date and time in the future.';
  if (has('BAD_STATUS')) return 'This has already changed. Pull down to refresh.';
  if (has('items_offer_price_check')) return 'The offer price must be lower than the price.';
  if (has('TOO_LATE')) return 'It is too late to cancel this now.';
  if (has('INSUFFICIENT_STOCK')) return 'Not enough stock for one of the items.';
  if (has('SHOP_CLOSED')) return 'This shop is closed right now.';
  if (has('SLOT_TAKEN') || has('bookings_one_slot')) return 'That time slot is already booked. Pick another.';
  if (has('NOT_PURCHASED')) return 'You can review only after a completed order or booking.';
  if (has('reviews_one_each')) return "You've already reviewed this.";
  if (has('PAST_DATE')) return 'Choose a future date and time.';
  if (has('NOT_FOUND')) return 'This is no longer available.';
  if (has('same_password') || has('should be different')) return 'This is your current password. Please enter a new one.';
  if (has('already_exists') || has('email_exists')) return 'Email already registered.';
  if (has('invalid_credentials') || has('Invalid login')) return 'Invalid email or password.';
  if (has('email_not_confirmed')) return 'Please confirm your email first. Check your inbox.';
  if (has('email_address_invalid') || has('validation_failed')) return 'Please enter a valid email.';
  if (has('weak_password')) return 'Please choose a stronger password.';
  if (has('rate_limit')) return 'Too many attempts. Please wait a minute and try again.';
  if (has('42501') || has('NOT_ALLOWED') || has('permission')) return "You don't have permission to do that.";
  if (has('23505')) return 'Already exists.';
  if (has('SocketException') || has('ClientException') || has('Failed host lookup')) {
    return 'No connection. Reconnect and try again.';
  }
  return 'Something went wrong. Please try again.';
}

class AppState extends ChangeNotifier {
  AppState(this.api, this.prefs) {
    region = prefs.getString('state') ?? 'Odisha';
    district = prefs.getString('district') ?? 'Keonjhar';
    locality = prefs.getString('locality') ?? '';
    themeMode = prefs.getString('theme') == 'light' ? ThemeMode.light : ThemeMode.dark;
    recovering = prefs.getBool('recovery') ?? false;
  }

  final Api api;
  final SharedPreferences prefs;

  Rec? me;
  bool guest = false, recovering = false, loading = true, loadFailed = false;
  List<Rec> businesses = [], orders = [], bookings = [], notifications = [], reviews = [], categories = [];
  Map<String, String> codes = {};
  List<Rec> addresses = [];
  Set<String> stockAlerts = {}; // item ids the buyer is waiting for
  List<Rec> docs = []; // the seller's uploaded papers
  List<Rec> vehicleDocs = [];

  /// Opens a shop from a notification; set by the app.
  void Function(String bizId)? openShop;

  late String region, district, locality; // region is the Indian state
  late ThemeMode themeMode;

  // Buyer data kept on this phone.
  Map<String, Map<String, int>> cart = {};
  Map<String, String> fulfilment = {};
  Set<String> saved = {};

  // Which tab is open, and which order a notification pointed to.
  int tab = 0;
  bool showServices = false;
  String? highlight;
  String? activeBizId;

  /// Set by push alerts, to unregister this phone while still signed in.
  Future<void> Function()? beforeLogout;

  StreamSubscription<AuthSignal>? _auth;
  Timer? _debounce;

  bool get isOwner => me?['role'] == 'owner';

  Future<void> start() async {
    _auth = api.auth.listen(_onAuth, onError: (Object e) {
      toast('That email link has expired or was already used. Please request a new one.', error: true);
    });
    await refresh();
    if (!recovering) await _restore();
    loading = false;
    notifyListeners();
    api.subscribe(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 500), refresh);
    });
  }

  @override
  void dispose() {
    _auth?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _onAuth(AuthSignal s) async {
    if (s == AuthSignal.recovery) {
      recovering = true;
      await prefs.setBool('recovery', true);
      _clearSession();
      _home();
    } else if (s == AuthSignal.signedIn && me == null && !recovering) {
      await _restore();
    } else if (s == AuthSignal.signedOut && me != null) {
      _clearSession();
      _home();
    }
    notifyListeners();
  }

  void _home() => navigator.currentState?.popUntil((r) => r.isFirst);

  Future<void> _restore() async {
    final id = api.userId;
    if (id == null || me != null) return;
    try {
      final p = await api.profile(id);
      if (p == null || recovering) return;
      me = p;
      guest = false;
      tab = 0;
      _loadLocal();
      tellLocation();
      await refresh();
      _home();
      notifyListeners();
    } catch (e) {
      toast(friendlyError(e), error: true);
    }
  }

  void _clearSession() {
    me = null;
    guest = false;
    tab = 0;
    orders = [];
    bookings = [];
    notifications = [];
    codes = {};
    addresses = [];
    stockAlerts = {};
    docs = [];
    vehicleDocs = [];
    cart = {};
    fulfilment = {};
    saved = {};
    activeBizId = null;
    highlight = null;
  }

  Future<void> refresh() async {
    try {
      final r = await Future.wait([
        api.select('businesses'),
        api.select('items', newestFirst: false),
        api.select('reviews'),
        api.select('categories'),
      ]);
      final items = r[1];
      businesses = [
        for (final b in r[0]) {...b, 'items': items.where((i) => i['business_id'] == b['id']).toList()}
      ];
      reviews = r[2];
      categories = r[3];
      if (api.userId != null && !recovering) {
        final p = await Future.wait([
          api.select('orders'),
          api.select('bookings'),
          api.select('notifications'),
          api.select('handover_codes'),
        ]);
        if (!isOwner) {
          final mine = await Future.wait([api.select('addresses', newestFirst: false), api.select('stock_alerts')]);
          addresses = mine[0];
          stockAlerts = {for (final a in mine[1]) '${a['item_id']}'};
        }
        if (isOwner) {
          docs = await api.select('business_docs');
          vehicleDocs = await api.select('vehicle_docs');
        }
        final fresh = p[2];
        // Announce notifications that arrived while the app is open.
        if (me != null && notifications.isNotEmpty || me != null && !loading) {
          final known = notifications.map((n) => n['id']).toSet();
          final added = fresh.where((n) => !known.contains(n['id']) && n['read'] != true).toList();
          if (added.isNotEmpty && known.isNotEmpty) toast('${added.first['title']}: ${added.first['message']}');
        }
        orders = p[0];
        bookings = p[1];
        notifications = fresh;
        codes = {for (final c in p[3]) '${c['order_id'] ?? c['booking_id']}': '${c['code']}'};
      }
      loadFailed = false;
    } catch (e) {
      loadFailed = true;
      debugPrint('load failed: $e');
    }
    notifyListeners();
  }

  /// Runs a write, reports problems, then reloads. Returns false on failure.
  Future<bool> run(Future<void> Function() action, [String? done]) async {
    try {
      await action();
      if (done != null) toast(done);
      await refresh();
      return true;
    } catch (e) {
      toast(friendlyError(e), error: true);
      await refresh();
      return false;
    }
  }

  // ── session ──
  Future<void> login(String email, String password) async {
    await api.signIn(email, password);
    await _restore();
  }

  Future<void> logout() async {
    try {
      await beforeLogout?.call().timeout(const Duration(seconds: 4));
    } catch (_) {}
    _clearSession();
    _home();
    notifyListeners();
    try {
      await api.signOut();
    } catch (_) {}
  }

  Future<void> finishRecovery() async {
    // Sign out first, so the reset session can never log in by itself.
    try {
      await api.signOut();
    } catch (_) {}
    await prefs.remove('recovery');
    recovering = false;
    _clearSession();
    notifyListeners();
  }

  void browseAsGuest() {
    guest = true;
    tab = 0;
    notifyListeners();
  }

  bool wantsShop = false; // opens sign-up as a seller

  void leaveGuest() {
    guest = false;
    _home();
    notifyListeners();
  }

  // ── on-device data ──
  void _loadLocal() {
    try {
      final j = jsonDecode(prefs.getString('cust.${me!['id']}') ?? '{}') as Map<String, dynamic>;
      cart = {
        for (final e in (j['cart'] as Map? ?? {}).entries)
          '${e.key}': {for (final i in (e.value as Map).entries) '${i.key}': (i.value as num).toInt()}
      };
      fulfilment = Map<String, String>.from(j['fulfilment'] as Map? ?? {});
      saved = Set<String>.from(j['saved'] as List? ?? []);
    } catch (_) {
      cart = {};
    }
  }

  void changed() {
    if (me != null) {
      prefs.setString('cust.${me!['id']}', jsonEncode({'cart': cart, 'fulfilment': fulfilment, 'saved': saved.toList()}));
    }
    notifyListeners();
  }

  void setTheme(ThemeMode m) {
    themeMode = m;
    prefs.setString('theme', m == ThemeMode.light ? 'light' : 'dark');
    notifyListeners();
  }

  void setLocation(String s, String d, String l) {
    region = s;
    district = d;
    locality = l.trim();
    prefs.setString('state', region);
    prefs.setString('district', district);
    prefs.setString('locality', locality);
    tellLocation();
    notifyListeners();
  }

  /// Lets district announcements reach this person. Never blocks the app.
  Future<void> tellLocation() async {
    if (me == null) return;
    try {
      await api.rpc('set_my_location', {'p_state': region, 'p_district': district});
    } catch (e) {
      debugPrint('location: $e');
    }
  }

  // ── queries ──
  Rec? biz(String? id) {
    for (final b in businesses) {
      if (b['id'] == id) return b;
    }
    return null;
  }

  List<Rec> get nearby {
    final d = district.toLowerCase(), l = locality.toLowerCase();
    return businesses.where((b) {
      if (approvalOf(b) != 'approved') return false;
      if ('${b['state'] ?? 'Odisha'}' != region) return false;
      // Vehicle owners choose where they work, wherever they are based.
      if (b['type'] == 'move') return liveVehicles(b).isNotEmpty && servesArea(b, district, locality);
      if ('${b['district'] ?? ''}'.trim().toLowerCase() != d) return false;
      return l.isEmpty || '${b['locality'] ?? ''}'.toLowerCase().contains(l);
    }).toList();
  }

  List<Rec> get myBiz => businesses.where((b) => b['owner_id'] == me?['id']).toList();
  Rec? get activeBiz {
    final mine = myBiz;
    if (mine.isEmpty) return null;
    return mine.firstWhere((b) => b['id'] == activeBizId, orElse: () => mine.first);
  }

  List<Rec> get myOrders => orders.where((o) => o['customer_id'] == me?['id']).toList();
  List<Rec> get myBookings => bookings.where((o) => o['customer_id'] == me?['id']).toList();
  List<Rec> get shopOrders {
    final ids = myBiz.map((b) => b['id']).toSet();
    return orders.where((o) => ids.contains(o['business_id'])).toList();
  }

  List<Rec> get shopBookings {
    final ids = myBiz.map((b) => b['id']).toSet();
    return bookings.where((o) => ids.contains(o['business_id'])).toList();
  }

  int get newWork =>
      shopOrders.where((o) => o['status'] == 'Pending').length +
      shopBookings.where((o) => o['status'] == 'Requested').length;
  int get unread => notifications.where((n) => n['read'] != true).length;
  int get cartCount => cart.values.fold(0, (s, c) => s + c.values.fold(0, (a, q) => a + q));

  // ── buyer actions ──
  void qty(Rec b, Rec item, int delta) {
    if (me == null) {
      toast('Please log in or create an account to continue.');
      leaveGuest();
      return;
    }
    if (delta > 0 && b['status'] != 'Open') return toast('This shop is closed right now', error: true);
    final c = cart.putIfAbsent('${b['id']}', () => {});
    final next = max(0, (c['${item['id']}'] ?? 0) + delta);
    final stock = item['stock'] as int?;
    if (delta > 0 && stock != null && next > stock) {
      toast('Only $stock in stock', error: true);
    } else if (next == 0) {
      c.remove('${item['id']}');
    } else {
      c['${item['id']}'] = next;
    }
    if (c.isEmpty) cart.remove('${b['id']}');
    changed();
  }

  /// Puts a past order back in the cart, skipping what can't be bought now.
  void orderAgain(Rec order) {
    final b = biz('${order['business_id']}');
    if (b == null || approvalOf(b) != 'approved') return toast('This shop is not available any more', error: true);
    if (b['status'] != 'Open') return toast('This shop is closed right now', error: true);
    final c = <String, int>{};
    var missing = 0;
    for (final line in (order['items'] as List? ?? []).cast<Map<dynamic, dynamic>>()) {
      final found = (b['items'] as List<Rec>).where((i) => i['id'] == line['id']);
      final want = num0(line['qty']).toInt();
      final have = found.isEmpty ? 0 : (found.first['stock'] as int?) ?? want;
      final q = min(want, have);
      if (q < want) missing++;
      if (q > 0) c['${line['id']}'] = q;
    }
    if (c.isEmpty) return toast('None of these items are available now', error: true);
    cart['${b['id']}'] = c;
    tab = 2;
    changed();
    toast(missing > 0 ? 'Added to cart. Some items are short or gone.' : 'Added to cart');
  }

  Future<void> openNotification(Rec n) async {
    var link = n['link'] is Map ? n['link'] as Map : const {};
    var id = link['orderId']?.toString() ?? '';
    // A tapped push alert only carries ids, so look up where it points.
    if (id.isEmpty) {
      for (final x in notifications) {
        if ('${x['id']}' == '${n['id']}' && x['link'] is Map) link = x['link'] as Map;
      }
      id = link['orderId']?.toString() ?? '';
    }
    if (id.isNotEmpty) {
      highlight = id;
      showServices = bookings.any((b) => b['id'] == id);
      tab = 3;
    } else {
      if (link['bizId'] != null) activeBizId = '${link['bizId']}';
      highlight = null;
      tab = 0;
    }
    _home();
    notifyListeners();
    // A back-in-stock alert or a reply to a review opens that shop.
    if (id.isEmpty && !isOwner && link['bizId'] != null && biz('${link['bizId']}') != null) openShop?.call('${link['bizId']}');
    await run(() => api.update('notifications', '${n['id']}', {'read': true}));
  }
}
