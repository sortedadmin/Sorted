import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'state.dart';

const _native = MethodChannel('sorted/notify');

/// Registers this phone for order alerts and opens the order when one is tapped.
/// A problem here must never stop the app from working.
Future<void> startPush(AppState app) async {
  try {
    await Firebase.initializeApp();
    final messaging = FirebaseMessaging.instance;
    String? token, owner;

    Future<void> save() async {
      if (app.me != null && token != null) await app.api.rpc('save_fcm_token', {'p_token': token});
    }

    Future<void> sync() async {
      final id = app.me?['id'] as String?;
      if (id == owner) return;
      owner = id;
      if (id == null) return;
      try {
        await messaging.requestPermission();
        token ??= await messaging.getToken();
        await save();
      } catch (e) {
        owner = null; // try again on the next change
        debugPrint('push: $e');
      }
    }

    Future<void> open(RemoteMessage m) async {
      if (app.me == null) return;
      await app.refresh();
      await app.openNotification({'id': m.data['id'], 'link': {'orderId': m.data['orderId']}});
    }

    app.beforeLogout = () async {
      if (token != null) await app.api.rpc('delete_fcm_token', {'p_token': token});
    };
    messaging.onTokenRefresh.listen((t) {
      token = t;
      save().catchError((Object e) => debugPrint('push: $e'));
    });
    // With the app open Android shows nothing by itself, so play the alert sound.
    FirebaseMessaging.onMessage.listen((_) {
      _native.invokeMethod<void>('ding').catchError((Object _) {});
      app.refresh();
    });
    FirebaseMessaging.onMessageOpenedApp.listen(open);
    app.addListener(sync);
    await sync();
    final first = await messaging.getInitialMessage();
    if (first != null) await open(first);
    token ??= await messaging.getToken();
    debugPrint('push: phone registered with Firebase: ${token != null}');
  } catch (e) {
    debugPrint('push: unavailable: $e');
  }
}
