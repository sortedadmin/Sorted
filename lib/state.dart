import 'dart:async';

import 'package:flutter/material.dart';

import 'api.dart';

final messenger = GlobalKey<ScaffoldMessengerState>();
final navigator = GlobalKey<NavigatorState>();

void toast(String text, {bool error = false}) {
  messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? const Color(0xFFBE123C) : null));
}

double num0(dynamic v) => v == null ? 0 : double.tryParse('$v') ?? 0;
String money(dynamic v) {
  final n = num0(v);
  return '₹${n == n.roundToDouble() ? n.round() : n.toStringAsFixed(2)}';
}

String when(dynamic v) {
  final d = DateTime.tryParse('$v')?.toLocal();
  if (d == null) return '';
  return '${d.day}/${d.month}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String friendlyError(Object e) {
  final m = e.toString();
  if (m.contains('NOT_ALLOWED')) return 'This account is not an admin.';
  if (m.contains('invalid_credentials') || m.contains('Invalid login')) return 'Invalid email or password.';
  if (m.contains('email_not_confirmed')) return 'Please confirm your email first. Check your inbox.';
  if (m.contains('PAPERS_NEEDED')) return 'Registration, insurance and licence are all needed first.';
  if (m.contains('REASON_REQUIRED')) return 'Give a reason for rejecting.';
  if (m.contains('PHOTO_NEEDED')) return 'The seller has not sent a photo yet.';
  if (m.contains('PAST_DATE')) return 'Pick a date from today onwards.';
  if (m.contains('EMPTY')) return 'Write a title and a message.';
  if (m.contains('SocketException') || m.contains('ClientException') || m.contains('Failed host lookup')) {
    return 'No connection. Reconnect and try again.';
  }
  return 'Something went wrong. Please try again.';
}

List<Rec> _list(dynamic v) => [for (final x in (v as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

class AdminState extends ChangeNotifier {
  AdminState(this.api);
  final Api api;

  bool signedIn = false, loading = true, loadFailed = false;
  int tab = 0;
  Rec overview = {};
  List<Rec> shops = [], users = [], orders = [], reviews = [], reports = [], sales = [], categories = [], notifications = [];

  /// Set by push alerts, to unregister this phone while still signed in.
  Future<void> Function()? beforeLogout;

  Timer? _debounce;
  int _latest = 0;

  /// Shops whose approval change is on its way to the server.
  final working = <String>{};

  DateTime? _loadedAt;

  /// Shows a tab at once with what is already loaded. It reloads only for
  /// Orders (nothing tells the admin about new ones) or when the data is old.
  void show(int i) {
    tab = i;
    notifyListeners();
    final old = _loadedAt == null || DateTime.now().difference(_loadedAt!) > const Duration(seconds: 30);
    if (i == 3 || old) refresh();
  }

  Future<void> start() async {
    try {
      await _enter();
    } catch (e) {
      // Offline at start: keep the session and offer a retry.
      if (api.userId != null) {
        signedIn = true;
        loadFailed = true;
      }
    }
    loading = false;
    notifyListeners();
    api.subscribe(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 700), refresh);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<bool> _enter() async {
    final id = api.userId;
    if (id == null) return false;
    if (await api.role(id) != 'admin') {
      await api.signOut();
      return false;
    }
    signedIn = true;
    await refresh();
    return true;
  }

  Future<void> login(String email, String password) async {
    await api.signIn(email, password);
    if (!await _enter()) throw Exception('NOT_ALLOWED');
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await beforeLogout?.call().timeout(const Duration(seconds: 4));
    } catch (_) {}
    signedIn = false;
    tab = 0;
    _loadedAt = null;
    overview = {};
    shops = users = orders = reviews = reports = sales = notifications = [];
    navigator.currentState?.popUntil((r) => r.isFirst);
    notifyListeners();
    try {
      await api.signOut();
    } catch (_) {}
  }

  Future<void> refresh() async {
    if (!signedIn) return;
    final ticket = ++_latest;
    try {
      final r = await Future.wait<dynamic>([
        api.rpc('admin_overview'),
        api.rpc('admin_shops'),
        api.rpc('admin_users'),
        api.rpc('admin_orders'),
        api.rpc('admin_reviews'),
        api.rpc('admin_reports'),
        api.rpc('admin_sales'),
        api.categories(),
        api.notifications(),
      ]);
      // A newer reload has started, so these results may be out of date.
      if (!signedIn || ticket != _latest) return;
      overview = Map<String, dynamic>.from(r[0] as Map? ?? {});
      shops = _list(r[1]);
      users = _list(r[2]);
      orders = _list(r[3]);
      reviews = _list(r[4]);
      reports = _list(r[5]);
      sales = _list(r[6]);
      categories = _list(r[7]);
      notifications = _list(r[8]);
      loadFailed = false;
      _loadedAt = DateTime.now();
    } catch (e) {
      loadFailed = true;
      debugPrint('load failed: $e');
    }
    notifyListeners();
  }

  /// Runs a change and reports problems. Reloading happens in the background.
  Future<bool> run(Future<void> Function() action, [String? done]) async {
    try {
      await action();
      if (done != null) toast(done);
      refresh();
      return true;
    } catch (e) {
      toast(friendlyError(e), error: true);
      refresh();
      return false;
    }
  }

  Future<void> setApproval(Rec s, String approval, String done, [String? note]) async {
    final id = '${s['id']}';
    if (!working.add(id)) return; // already being changed
    notifyListeners();
    try {
      await api.rpc('admin_set_shop', {'p_id': id, 'p_approval': approval, 'p_note': note});
      // Show the result now instead of waiting for everything to reload.
      _latest++;
      shops = [for (final x in shops) x['id'] == id ? {...x, 'approval': approval, 'review_note': note} : x];
      toast(done);
    } catch (e) {
      toast(friendlyError(e), error: true);
    }
    working.remove(id);
    notifyListeners();
    refresh();
  }

  List<Rec> get pending => shops.where((s) => s['approval'] == 'pending').toList();
  int get openReports => reports.where((r) => r['status'] == 'open').length;
  int get unread => notifications.where((n) => n['read'] != true).length;

  Rec? shop(String? id) {
    for (final s in shops) {
      if (s['id'] == id) return s;
    }
    return null;
  }

  bool isBlocked(String? id) => users.any((u) => u['id'] == id && u['blocked'] == true);

  /// Where a notification points: approvals or reports.
  String target(Rec n) => n['link'] is Map ? '${(n['link'] as Map)['tab']}' : '';

  /// The business whose vehicle papers a notification is about.
  String? vehicleShop(Rec n) {
    final link = n['link'];
    return link is Map && link['itemId'] != null ? link['bizId']?.toString() : null;
  }
}
