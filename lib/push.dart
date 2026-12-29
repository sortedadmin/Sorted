import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'home.dart';
import 'state.dart';

const _native = MethodChannel('sorted/notify');

/// Registers this phone for admin alerts. A problem here must never stop the app.
Future<void> startPush(AdminState app) async {
  try {
    await Firebase.initializeApp();
    final messaging = FirebaseMessaging.instance;
    String? token;
    var saved = false;

    Future<void> sync() async {
      if (!app.signedIn) {
        saved = false;
        return;
      }
      if (saved) return;
      saved = true;
      try {
        await messaging.requestPermission();
        token ??= await messaging.getToken();
        if (token != null) await app.api.rpc('save_fcm_token', {'p_token': token});
      } catch (e) {
        saved = false; // try again on the next change
        debugPrint('push: $e');
      }
    }

    Future<void> open(RemoteMessage m) async {
      final context = navigator.currentContext;
      if (!app.signedIn || context == null) return;
      await app.refresh();
      final n = app.notifications.where((n) => '${n['id']}' == '${m.data['id']}').firstOrNull;
      if (context.mounted) openTarget(context, app, n == null ? 'approvals' : app.target(n));
    }

    app.beforeLogout = () async {
      if (token != null) await app.api.rpc('delete_fcm_token', {'p_token': token});
    };
    messaging.onTokenRefresh.listen((t) {
      token = t;
      saved = false;
      sync();
    });
    FirebaseMessaging.onMessage.listen((_) {
      _native.invokeMethod<void>('ding').catchError((Object _) {});
      app.refresh();
    });
    FirebaseMessaging.onMessageOpenedApp.listen(open);
    app.addListener(sync);
    await sync();
    final first = await messaging.getInitialMessage();
    if (first != null) await open(first);
  } catch (e) {
    debugPrint('push: unavailable: $e');
  }
}
