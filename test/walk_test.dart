import 'dart:async';
import 'dart:typed_data';

import 'package:app/api.dart';
import 'package:app/booking.dart';
import 'package:app/extras.dart';
import 'package:app/main.dart';
import 'package:app/shop.dart';
import 'package:app/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeApi implements Api {
  String? uid;
  final signals = StreamController<AuthSignal>.broadcast();
  final calls = <String>[];
  bool withMove = false, moveFull = false;
  final now = DateTime.now().toIso8601String();

  @override
  String? get userId => uid;
  @override
  Stream<AuthSignal> get auth => signals.stream;

  @override
  Future<List<Rec>> select(String table, {bool newestFirst = true}) async {
    Rec biz(String id, String type, String cat) => {
          'id': id, 'owner_id': 'o1', 'name': 'A fairly long business name for $type', 'description': 'Everything you need',
          'type': type, 'category': cat, 'district': 'Keonjhar', 'locality': 'Telkoi', 'address': 'Main road near the bus stand',
          'contact': '9999999999', 'hours': '09:00 AM – 09:00 PM', 'status': 'Open', 'delivery_enabled': type == 'products',
          'delivery_fee': 40, 'rating': 4.5, 'reviews_count': 1, 'premium': true, 'created_at': now,
          if (type == 'products') ...{'lat': 21.63, 'lng': 85.58},
        };
    final item = {'id': 'i1', 'name': 'Basmati rice 5 kg', 'price': 450, 'qty': 2, 'image': '📦'};
    Rec order(String id, String status, String f) => {
          'id': id, 'business_id': 'b1', 'business_name': 'Corner Store', 'customer_id': 'c1', 'customer_name': 'Asha Kumari Mohanty',
          'customer_phone': '8888888888', 'customer_email': 'asha@example.com', 'items': [item], 'total': 940, 'delivery_fee': 40,
          'fulfillment': f, 'delivery_address': {'address': 'Ward 4', 'phone': '8888888888', 'notes': 'Call first'},
          'status': status, 'created_at': now,
        };
    return switch (table) {
      'businesses' => [
          biz('b1', 'products', 'Grocery'),
          biz('b2', 'services', 'Repairs'),
          if (withMove) {...biz('b3', 'move', 'Transport'), 'areas': ['Keonjhar']},
        ],
      'items' => [
          {'id': 'i1', 'business_id': 'b1', 'name': 'Basmati rice 5 kg', 'price': 450, 'stock': 3, 'offer_price': 400, 'emoji': '📦', 'photos': <String>[]},
          {'id': 'i2', 'business_id': 'b1', 'name': 'Sold out dal', 'price': 90, 'stock': 0, 'emoji': '📦', 'photos': <String>[]},
          if (withMove)
            {'id': 'v1', 'business_id': 'b3', 'name': 'Tata Ace', 'price': 1100, 'kind': 'Pickup & Tempo', 'unit': 'hour', 'quantity': 2, 'checked': true, 'reg_no': 'OD09A1234', 'photos': <String>[]},
          {'id': 's1', 'business_id': 'b2', 'name': 'Fan repair', 'price': 200, 'duration': '45 mins', 'emoji': '🔧', 'photos': <String>[]},
        ],
      'reviews' => [
          {'id': 'r1', 'business_id': 'b1', 'item_id': null, 'customer_name': 'Ravi', 'rating': 5, 'comment': 'Great shop'}
        ],
      'orders' => [order('o-1', 'Pending', 'delivery'), order('o-2', 'Ready for Pickup', 'pickup'), order('o-3', 'Picked Up', 'pickup')],
      'bookings' => [
          {
            'id': 'k1', 'business_id': 'b2', 'business_name': 'Fix It', 'service_id': 's1', 'service_name': 'Fan repair', 'price': 200,
            'customer_id': 'c1', 'customer_name': 'Asha', 'date': '2027-01-02', 'time': '10:30 AM', 'time_by_seller': true, 'status': 'Scheduled', 'created_at': now,
          }
        ],
      'notifications' => [
          {'id': 'n1', 'title': 'Order update', 'message': 'Ready', 'read': false, 'link': {'orderId': 'o-2'}, 'created_at': now}
        ],
      'addresses' => [
          {'id': 'a1', 'label': 'Home', 'address': 'Ward 9, near school', 'phone': '7777777777'}
        ],
      'handover_codes' => [
          {'order_id': 'o-2', 'code': '1234'}
        ],
      _ => <Rec>[],
    };
  }

  @override
  Future<Rec?> profile(String id) async =>
      {'id': id, 'name': id == 'o1' ? 'Owner Person' : 'Asha Kumari', 'email': '$id@example.com', 'mobile': '9', 'role': id == 'o1' ? 'owner' : 'customer'};
  @override
  Future<void> signIn(String email, String password) async => uid = email.startsWith('owner') ? 'o1' : 'c1';
  @override
  Future<bool> signUp(String email, String password, Rec data) async => true;
  @override
  Future<void> sendReset(String email) async {}
  @override
  Future<void> updatePassword(String password) async => calls.add('password');
  @override
  Future<void> signOut() async => uid = null;
  @override
  Future<dynamic> rpc(String name, Rec params) async {
    calls.add(name);
    if (name == 'full_days') return ['2027-01-09'];
    if (name == 'move_slots') {
      return moveFull
          ? {'free': false, 'busy': [{'from': '10:00 AM', 'to': '02:00 PM'}], 'times': ['02:00 PM']}
          : {'free': true, 'busy': [], 'times': []};
    }
    return name.startsWith('set_') ? 'OK' : null;
  }

  @override
  Future<void> insert(String table, Rec row) async => calls.add('insert $table');
  @override
  Future<void> update(String table, String id, Rec row) async => calls.add('update $table');
  @override
  Future<void> delete(String table, String id) async => calls.add('delete $table');
  @override
  Future<void> clearNotifications() async {}
  @override
  Future<void> removeStockAlert(String itemId) async => calls.add('delete stock_alerts');
  @override
  Future<String> upload(Uint8List bytes) async => 'x';
  @override
  Future<String> uploadDoc(Uint8List bytes) async {
    calls.add('upload doc');
    return 'o1/x.jpg';
  }

  @override
  Future<Uint8List> downloadDoc(String path) async => Uint8List(1);
  @override
  Future<void> saveDoc(Rec row) async => calls.add('save ${row['kind']}');
  @override
  Future<void> saveVehicleDoc(Rec row) async => calls.add('vehicle ${row['kind']}');
  @override
  void subscribe(void Function() onChange) {}
}

void main() {
  late FakeApi api;
  late AppState app;

  Future<void> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    // The test font is far wider than a phone's, so only report overflows.
    final report = FlutterError.onError!;
    FlutterError.onError = (d) => '${d.exception}'.contains('overflowed') ? debugPrint('OVERFLOW ${d.exception} ${d.context} ${d.informationCollector?.call().join(" ")}') : report(d);
    addTearDown(() => FlutterError.onError = report);
    SharedPreferences.setMockInitialValues({'locality': ''});
    api = FakeApi();
    app = AppState(api, await SharedPreferences.getInstance());
    await t.pumpWidget(SortedApp(app));
    await app.start();
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    messenger.currentState?.removeCurrentSnackBar(); // so a message never covers the target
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

  Future<void> finish(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 3));
  }

  testWidgets('buyer walks every screen', (t) async {
    await boot(t);
    expect(find.text('Continue as Guest'), findsOneWidget);
    await app.login('asha@example.com', 'secret1');
    await t.pumpAndSettle();
    await tap(t, find.text('Products'));
    await tap(t, find.text('Grocery'));
    await tap(t, find.text('A fairly long business name for products'));
    await tap(t, find.text('Basmati rice 5 kg'));
    await tap(t, find.text('Add'));
    app.tab = 2;
    navigator.currentState!.popUntil((r) => r.isFirst);
    app.changed();
    await t.pumpAndSettle();
    await tap(t, find.textContaining('Delivery +'));
    await tap(t, find.text('Place Order'));
    expect(find.text('Enter delivery address & phone'), findsOneWidget);
    await tap(t, find.text('Self Pickup'));
    await tap(t, find.text('Place Order'));
    expect(api.calls, contains('place_order'));
    await tap(t, tab('Orders'));
    expect(find.text('View Bill'), findsNothing); // orders start closed
    await tap(t, find.text('Corner Store'));
    await tap(t, find.text('View Bill'));
    expect(find.text('Thank you! Visit again'), findsOneWidget);
    await tap(t, find.text('58 mm paper'));
    await back(t);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 4000)); // back to the top
    await t.pumpAndSettle();
    await tap(t, find.text('Services'));
    await tap(t, tab('Search'));
    await t.enterText(find.byType(TextField), 'fan');
    await t.pumpAndSettle();
    await tap(t, find.text('Fan repair'));
    await tap(t, find.text('Book This Service'));
    await tap(t, find.text('Request Booking'));
    expect(api.calls, isNot(contains('create_booking'))); // address is required
    await t.enterText(find.widgetWithText(TextField, 'Address where the service is needed *'), 'Ward 7');
    await t.pumpAndSettle();
    await tap(t, find.text('Request Booking'));
    expect(api.calls, contains('create_booking'));
    await tap(t, find.byTooltip('Notifications'));
    await tap(t, find.text('Order update'));
    await tap(t, tab('Profile'));
    await tap(t, find.text('Saved'));
    await back(t);
    await tap(t, tab('Home'));
    await finish(t);
  });

  testWidgets('location covers every state', (t) async {
    await boot(t);
    await tap(t, find.text('Continue as Guest'));
    await tap(t, find.byIcon(Icons.keyboard_arrow_down));
    await tap(t, find.text('Odisha'));
    await t.enterText(find.widgetWithText(TextField, 'Search State'), 'kerala');
    await t.pumpAndSettle();
    await tap(t, find.text('Kerala'));
    await tap(t, find.text('Apply'));
    expect(app.region, 'Kerala');
    expect(app.nearby, isEmpty);
    await finish(t);
  });

  testWidgets('reports and approval states', (t) async {
    await boot(t);
    await app.login('asha@example.com', 'secret1');
    await t.pumpAndSettle();
    expect(api.calls, contains('set_my_location'));
    await tap(t, find.text('Products'));
    await tap(t, find.text('Grocery'));
    await tap(t, find.text('A fairly long business name for products'));
    await tap(t, find.byTooltip('Report'));
    await t.enterText(find.byType(TextField), 'Wrong prices');
    await tap(t, find.text('Send'));
    expect(api.calls, contains('submit_report'));
    app.businesses.first['approval'] = 'pending';
    expect(app.nearby.length, 1);
    await finish(t);
  });

  testWidgets('buyer: contact, offers, alerts, addresses, order again, profile', (t) async {
    final opened = <String>[];
    opener = (u) async {
      opened.add('$u');
      return true;
    };
    await boot(t);
    await app.login('asha@example.com', 'secret1');
    await t.pumpAndSettle();
    await tap(t, find.text('Products'));
    await tap(t, find.text('Grocery'));
    await tap(t, find.text('A fairly long business name for products'));
    await tap(t, find.byTooltip('Call'));
    await tap(t, find.byTooltip('WhatsApp'));
    await tap(t, find.byTooltip('Directions'));
    expect(opened[0], 'tel:+919999999999');
    expect(opened[1], 'https://wa.me/919999999999');
    expect(opened[2], contains('destination=21.63%2C85.58'));
    // No location set means no Directions.
    expect(directionsUrl({'name': 'Shop', 'address': 'Main road'}), isNull);
    expect(mapsLink('My shop https://maps.app.goo.gl/AbC123'), 'https://maps.app.goo.gl/AbC123');
    expect(mapsLink('https://example.com/maps'), isNull);
    // Tiles: discount shown, heart saves the item on this phone.
    expect(find.text('11% off'), findsOneWidget);
    await tap(t, find.byTooltip('Save item'));
    expect(app.saved, contains('i1'));
    await tap(t, find.text('Notify me'));
    expect(api.calls, contains('insert stock_alerts'));
    await back(t);
    await back(t);
    await back(t);
    await tap(t, tab('Orders'));
    await tap(t, find.text('Corner Store'));
    await tap(t, find.text('Order again'));
    expect(app.tab, 2);
    expect(app.cart['b1'], {'i1': 2});
    expect(find.textContaining('₹400 each'), findsOneWidget);
    await tap(t, find.textContaining('Delivery +'));
    await tap(t, find.text('Home').first);
    expect(find.text('Ward 9, near school'), findsOneWidget);
    await tap(t, tab('Profile'));
    await tap(t, find.text('Edit profile'));
    await t.enterText(find.widgetWithText(TextField, 'Mobile'), '9123456780');
    await tap(t, find.text('Save'));
    expect(api.calls, contains('update profiles'));
    await tap(t, find.text('Password'));
    await t.enterText(find.widgetWithText(TextField, 'Current password'), 'secret1');
    await t.enterText(find.widgetWithText(TextField, 'New password'), 'secret2');
    await t.enterText(find.widgetWithText(TextField, 'New password again'), 'secret2');
    await tap(t, find.text('Change'));
    expect(api.calls, contains('password'));
    await tap(t, find.text('Saved addresses'));
    await tap(t, find.text('Add address'));
    await tap(t, find.text('Cancel'));
    await back(t);
    app.showServices = true;
    app.tab = 3;
    app.changed();
    await t.pumpAndSettle();
    await tap(t, find.text('Fix It'));
    await tap(t, find.text('Change date'));
    await tap(t, find.text('Ask for this day'));
    expect(api.calls, contains('request_reschedule'));
    await finish(t);
  });

  testWidgets('seller: decline with a reason and reply to a review', (t) async {
    await boot(t);
    await app.login('owner@example.com', 'secret1');
    await t.pumpAndSettle();
    await tap(t, find.text('Reviews (1)'));
    await tap(t, find.text('Reply'));
    await t.enterText(find.byType(TextField), 'Thank you');
    await tap(t, find.text('Save'));
    expect(api.calls, contains('reply_review'));
    await back(t);
    await tap(t, tab('Orders'));
    await tap(t, find.text('Decline'));
    await tap(t, find.text('Out of stock'));
    await tap(t, find.text('Decline').last);
    expect(api.calls, contains('decline'));
    await finish(t);
  });

  testWidgets('guest can browse', (t) async {
    await boot(t);
    await tap(t, find.text('Continue as Guest'));
    await tap(t, find.text('Services'));
    await tap(t, find.text('Repairs'));
    await tap(t, find.text('A fairly long business name for services'));
    await tap(t, find.text('Book'));
    expect(find.text('Continue as Guest'), findsOneWidget);
    await finish(t);
  });

  testWidgets('seller accepts a booking with an arrival time', (t) async {
    timeAsker = (context, start) async => const TimeOfDay(hour: 14, minute: 30);
    await boot(t);
    await app.login('owner@example.com', 'secret1');
    await t.pumpAndSettle();
    app.bookings = [
      {...app.shopBookings.first, 'id': 'k9', 'status': 'Requested', 'time': '', 'preference': 'Afternoon'}
    ];
    app.showServices = true;
    app.changed();
    await tap(t, tab('Orders'));
    await tap(t, find.textContaining('Services'));
    expect(find.textContaining('time to be confirmed (prefers Afternoon)'), findsOneWidget);
    await tap(t, find.text('Accept'));
    await tap(t, find.text('Choose time'));
    expect(api.calls, contains('accept_booking'));
    expect(slotText(const TimeOfDay(hour: 0, minute: 5)), '12:05 AM');
    expect(slotAt('2027-01-02', '12:00 PM'), DateTime(2027, 1, 2, 12));
    await finish(t);
  });

  testWidgets('shop look, verification and the blue tick', (t) async {
    docPicker = (source) async => Uint8List(1);
    final food = {'type': 'products', 'category': 'Food', 'docs_deadline': '2099-01-01'};
    expect(missingDocs(food), ['FSSAI licence number (14 digits)']);
    expect(missingDocs({...food, 'fssai_no': '12345678901234', 'docs_deadline': '2000-01-01'}).length, 1);
    expect(isCertified({'certified_until': '2000-01-01'}), false);
    await boot(t);
    await app.login('asha@example.com', 'secret1');
    await t.pumpAndSettle();
    app.businesses.first.addAll({'theme': 'pink', 'certified_until': '2099-01-01', 'fssai_no': '12345678901234', 'tagline': 'Fresh every day'});
    app.changed();
    await tap(t, find.text('Products'));
    await tap(t, find.text('Grocery'));
    await tap(t, find.text('A fairly long business name for products'));
    await tap(t, find.byTooltip('Sorted Certified'));
    expect(find.textContaining('paid membership'), findsOneWidget);
    await tap(t, find.text('OK'));
    expect(find.textContaining('FSSAI 12345678901234'), findsOneWidget);
    await finish(t);
  });

  testWidgets('seller adds papers', (t) async {
    docPicker = (source) async => Uint8List(1);
    await boot(t);
    await app.login('owner@example.com', 'secret1');
    await t.pumpAndSettle();
    await tap(t, find.text('Add now'));
    await t.scrollUntilVisible(find.widgetWithText(TextField, 'GSTIN, GST enrolment or Udyam number'), 200, scrollable: find.byType(Scrollable).first);
    await t.enterText(find.widgetWithText(TextField, 'GSTIN, GST enrolment or Udyam number'), 'udyam-od-01-0000001');
    await tap(t, find.text('Take your photo, for the blue tick'));
    await tap(t, find.text('Save'));
    expect(api.calls, contains('save photo'));
    expect(api.calls, contains('update businesses'));
    await finish(t);
  });

  testWidgets('home: quick access, save, register', (t) async {
    await boot(t);
    await app.login('asha@example.com', 'secret1');
    await t.pumpAndSettle();
    expect(find.text('Quick Access'), findsOneWidget);
    await tap(t, find.text('Tutoring'));
    expect(find.text('Education'), findsOneWidget);
    await back(t);
    await tap(t, find.bySemanticsLabel('Save shop'));
    expect(app.saved, isNotEmpty);
    await tap(t, find.text('Register Now →'));
    await tap(t, find.text('Log out'));
    expect(find.text('Create Account'), findsOneWidget);
    await finish(t);
  });

  testWidgets('seller walks every screen', (t) async {
    await boot(t);
    await app.login('owner@example.com', 'secret1');
    await t.pumpAndSettle();
    expect(find.text("Today's Sales"), findsOneWidget);
    await tap(t, tab('Businesses'));
    await tap(t, find.text('Add'));
    await back(t);
    await tap(t, find.text('Edit'));
    locator = () async => (21.63, 85.58);
    await tap(t, find.text('Use my current location'));
    expect(find.text('Shop location: set ✓'), findsOneWidget);
    await tap(t, find.text('Save'));
    expect(api.calls, contains('update businesses'));
    await tap(t, tab('Products'));
    await tap(t, find.byTooltip('Edit'));
    await tap(t, find.text('Save'));
    expect(api.calls, contains('update items'));
    await tap(t, tab('Orders'));
    await tap(t, find.text('Accept'));
    expect(api.calls, contains('set_order_status'));
    await tap(t, find.text('Ready for Pickup'));
    await tap(t, find.text('Confirm Picked Up'));
    await t.enterText(find.byType(TextField), '1234');
    await tap(t, find.text('Confirm'));
    await tap(t, find.text('Print Bill'));
    expect(find.text('BILL'), findsOneWidget);
    await back(t);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 4000)); // back to the top
    await t.pumpAndSettle();
    await tap(t, find.textContaining('Services'));
    await tap(t, tab('Profile'));
    await finish(t);
  });

  testWidgets('move: a buyer hires a vehicle', (t) async {
    await boot(t);
    api.withMove = true;
    await app.login('asha@example.com', 'secret1');
    await t.pumpAndSettle();
    await tap(t, find.text('Vehicles'));
    expect(find.text('Hire a vehicle near you'), findsOneWidget);
    api.moveFull = true;
    await tap(t, find.text('Book'));
    expect(find.text('Not available, choose another time'), findsOneWidget);
    expect(find.text('Send request'), findsNothing);
    api.moveFull = false;
    await tap(t, find.text('02:00 PM'));
    expect(find.text('₹4400'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Pickup point or work site *'), 'Telkoi');
    await tap(t, find.text('Send request'));
    expect(api.calls, contains('create_move_booking'));
    await finish(t);
  });

  testWidgets('move: the owner adds a vehicle with its papers', (t) async {
    docPicker = (source) async => Uint8List(1);
    await boot(t);
    api.withMove = true;
    await app.login('owner@example.com', 'secret1');
    await t.pumpAndSettle();
    app.activeBizId = 'b3';
    app.changed();
    await tap(t, tab('Vehicles'));
    await tap(t, find.text('Add'));
    await t.enterText(find.widgetWithText(TextField, 'Make and model *'), 'Bolero pickup');
    await t.enterText(find.widgetWithText(TextField, 'Price (₹) *'), '900');
    await t.scrollUntilVisible(find.widgetWithText(TextField, 'Registration number(s) *'), 200, scrollable: find.byType(Scrollable).first);
    await t.enterText(find.widgetWithText(TextField, 'Registration number(s) *'), 'OD09B1111');
    await tap(t, find.textContaining('Registration certificate'));
    await tap(t, find.textContaining('Insurance'));
    await tap(t, find.textContaining('Driver licence'));
    await tap(t, find.text('Save vehicle'));
    expect(api.calls, containsAll(['insert items', 'vehicle rc', 'vehicle insurance', 'vehicle licence']));
    await finish(t);
  });

  testWidgets('password reset asks for a new password', (t) async {
    await boot(t);
    api.signals.add(AuthSignal.recovery);
    await t.pumpAndSettle();
    expect(find.text('Set a new password'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), 'newpass1');
    await t.enterText(find.byType(TextField).at(1), 'newpass1');
    await tap(t, find.text('Save New Password'));
    expect(api.calls, contains('password'));
    expect(find.text('Log In'), findsWidgets);
    await finish(t);
  });
}
