import 'dart:async';

import 'package:app/api.dart';
import 'package:app/main.dart';
import 'package:app/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeApi implements Api {
  String? uid;
  Completer<void>? hold; // keeps the server from answering
  final calls = <String>[];
  final now = DateTime.now().toIso8601String();

  @override
  String? get userId => uid;
  @override
  Future<void> signIn(String email, String password) async => uid = email.startsWith('admin') ? 'a1' : 'c1';
  @override
  Future<void> signOut() async => uid = null;
  @override
  Future<String?> role(String id) async => id == 'a1' ? 'admin' : 'customer';

  Rec shop(String id, String approval) => {
        'id': id, 'name': 'A fairly long shop name $approval', 'approval': approval, 'type': 'products', 'category': 'Grocery',
        'state': 'Odisha', 'district': 'Keonjhar', 'locality': 'Telkoi', 'address': 'Main road near the bus stand',
        'owner_name': 'Asha Kumari Mohanty', 'owner_mobile': '9999999999', 'owner_email': 'asha.mohanty@example.com', 'items': 1, 'premium': false,
      };

  @override
  Future<dynamic> rpc(String name, [Rec params = const {}]) async {
    calls.add(name);
    if (hold != null) await hold!.future;
    return switch (name) {
      'admin_overview' => {'orders_today': 2, 'bookings_today': 1, 'sales_today': 940, 'buyers': 3, 'sellers': 2, 'shops': 1, 'pending': 1, 'reports': 2},
      'admin_shops' => [shop('b1', 'pending'), shop('b2', 'approved')],
      'admin_users' => [
          {'id': 'c1', 'name': 'Asha', 'email': 'asha@example.com', 'mobile': '9', 'role': 'customer', 'blocked': false}
        ],
      'admin_orders' => [
          {'id': 'o1', 'kind': 'order', 'business_name': 'Corner Store', 'customer_name': 'Asha', 'total': 940, 'status': 'Pending', 'created_at': now,
           'items': [{'name': 'Rice', 'qty': 2, 'price': 450}], 'fulfillment': 'delivery', 'delivery_address': {'address': 'Ward 4', 'phone': '8'}},
        ],
      'admin_reviews' => [
          {'id': 'r1', 'shop': 'Corner Store', 'item': null, 'rating': 1, 'customer_name': 'Ravi', 'comment': 'Bad'}
        ],
      'admin_reports' => [
          {'id': 'p1', 'business_id': 'b2', 'user_id': null, 'shop': 'Corner Store', 'reason': 'Wrong prices', 'status': 'open', 'reporter': 'Asha', 'created_at': now},
          {'id': 'p2', 'business_id': 'b2', 'user_id': 'c1', 'reported_user': 'Asha', 'reason': 'Did not pay', 'status': 'open', 'reporter': 'Owner', 'created_at': now},
        ],
      'admin_sales' => [
          {'state': 'Odisha', 'district': 'Keonjhar', 'day': now.substring(0, 10), 'count': 2, 'amount': 940}
        ],
      'admin_announce' => 5,
      'admin_docs' => [
          {'kind': 'gst', 'path': 'u/x.pdf', 'uploaded_at': now}
        ],
      'admin_vehicles' => [
          {'id': 'v1', 'name': 'Tata Ace', 'kind': 'Pickup & Tempo', 'unit': 'hour', 'price': 1100, 'quantity': 2, 'reg_no': 'OD09A1234', 'photos': <String>[], 'checked': false,
           'docs': [{'kind': 'rc', 'path': 'u/rc.pdf'}]}
        ],
      _ => null,
    };
  }

  @override
  Future<List<Rec>> categories() async => [{'type': 'products', 'name': 'Grocery'}];
  @override
  Future<List<Rec>> items(String businessId) async => [{'id': 'i1', 'name': 'Basmati rice 5 kg', 'price': 450, 'photos': <String>[]}];
  @override
  Future<List<Rec>> notifications() async => [
        {'id': 'n1', 'title': 'Shop waiting for approval', 'message': 'New shop', 'read': false, 'link': {'tab': 'approvals'}, 'created_at': now}
      ];
  @override
  Future<void> markRead(String id) async => calls.add('read');
  @override
  Future<String> docUrl(String path) async => 'https://example.invalid/$path';
  @override
  void subscribe(void Function() onChange) {}
}

void main() {
  late FakeApi api;
  late AdminState app;

  Future<void> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final report = FlutterError.onError!;
    FlutterError.onError = (d) => '${d.exception}'.contains('overflowed') ? debugPrint('OVERFLOW ${d.exception} ${d.informationCollector?.call().join(" ")}') : report(d);
    addTearDown(() => FlutterError.onError = report);
    api = FakeApi();
    app = AdminState(api);
    await t.pumpWidget(AdminApp(app));
    await app.start();
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    messenger.currentState?.removeCurrentSnackBar();
    debugPrint('STEP $f');
    await t.pumpAndSettle();
    if (f.evaluate().isEmpty && find.byType(Scrollable).evaluate().isNotEmpty) {
      await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
    }
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle(const Duration(milliseconds: 100));
  }

  Future<void> back(WidgetTester t) async {
    navigator.currentState!.pop();
    await t.pumpAndSettle();
  }

  Finder tab(String label) => find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

  testWidgets('a normal account is refused', (t) async {
    await boot(t);
    await t.enterText(find.widgetWithText(TextField, 'Admin email'), 'asha@example.com');
    await tap(t, find.text('Log In'));
    expect(app.signedIn, isFalse);
    expect(api.uid, isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('tabs and approvals respond before the server does', (t) async {
    await boot(t);
    await app.login('admin@example.com', 'secret1');
    await t.pumpAndSettle();
    api.hold = Completer<void>();
    await t.tap(tab('Approvals'));
    await t.pump();
    expect(find.text('Approve'), findsOneWidget); // shown while the reload is still waiting
    await t.tap(find.text('Approve'));
    await t.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final old = api.hold!;
    api.hold = null;
    old.complete();
    await t.pumpAndSettle();
    expect(api.calls, contains('admin_set_shop'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('tabs are kept and only Orders reloads each time', (t) async {
    await boot(t);
    await app.login('admin@example.com', 'secret1');
    await t.pumpAndSettle();
    int loads() => api.calls.where((c) => c == 'admin_overview').length;
    final start = loads();
    await tap(t, tab('Shops'));
    await t.enterText(find.byType(TextField), 'fairly');
    await tap(t, tab('Home'));
    await tap(t, tab('Shops'));
    expect(find.widgetWithText(TextField, 'fairly'), findsOneWidget);
    expect(loads(), start);
    await tap(t, tab('Orders'));
    await tap(t, tab('Home'));
    await tap(t, tab('Orders'));
    expect(loads(), start + 2);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('vehicle papers can be approved', (t) async {
    await boot(t);
    await app.login('admin@example.com', 'secret1');
    await t.pumpAndSettle();
    app.shops = [...app.shops, {...api.shop('b3', 'approved'), 'name': 'Maa Tarini Express', 'type': 'move'}];
    await tap(t, tab('Shops'));
    await tap(t, find.text('Maa Tarini Express'));
    await tap(t, find.text('Approve vehicle'));
    expect(api.calls, contains('admin_check_vehicle'));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('admin walks every screen', (t) async {
    await boot(t);
    await app.login('admin@example.com', 'secret1');
    await t.pumpAndSettle();
    expect(find.text('Waiting approval'), findsOneWidget);
    await tap(t, tab('Approvals'));
    await tap(t, find.text('Approve'));
    expect(api.calls, contains('admin_set_shop'));
    await tap(t, find.text('Reject'));
    await t.enterText(find.byType(TextField), 'Blurry photo');
    await tap(t, find.text('OK'));
    await tap(t, find.text('Documents and items'));
    await tap(t, find.byTooltip('Remove item'));
    await tap(t, find.text('Remove'));
    expect(api.calls, contains('admin_delete_item'));
    await back(t);
    await tap(t, tab('Shops'));
    await tap(t, find.text('A fairly long shop name approved'));
    expect(find.text('Copy PDF link'), findsOneWidget);
    await tap(t, find.text('Give blue tick'));
    await tap(t, find.text('OK'));
    expect(api.calls, contains('admin_certify'));
    await tap(t, find.text('Featured on home'));
    expect(api.calls, contains('admin_feature'));
    await back(t);
    await tap(t, tab('Orders'));
    await tap(t, find.text('Corner Store'));
    await tap(t, tab('More'));
    await tap(t, find.text('Users'));
    await tap(t, find.text('Block'));
    await tap(t, find.text('Block').last);
    await back(t);
    await tap(t, find.text('Reports'));
    await tap(t, find.text('Close'));
    expect(api.calls, contains('admin_close_report'));
    await back(t);
    await tap(t, find.text('Reviews'));
    await tap(t, find.byTooltip('Remove review'));
    await tap(t, find.text('Remove'));
    expect(api.calls, contains('admin_delete_review'));
    await back(t);
    await tap(t, find.text('Announcement'));
    await t.enterText(find.widgetWithText(TextField, 'Title'), 'Hello');
    await t.enterText(find.widgetWithText(TextField, 'Message'), 'Festival offers');
    await tap(t, find.widgetWithText(FilledButton, 'Send'));
    await tap(t, find.widgetWithText(FilledButton, 'Send').last);
    expect(api.calls, contains('admin_announce'));
    await back(t);
    await tap(t, find.text('Categories'));
    await back(t);
    await tap(t, find.text('Sales by district'));
    await back(t);
    await tap(t, find.byTooltip('Notifications'));
    await tap(t, find.text('Shop waiting for approval'));
    expect(app.tab, 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 1));
  });
}
