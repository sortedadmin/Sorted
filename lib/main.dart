import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'auth.dart';
import 'buyer.dart';
import 'push.dart';
import 'seller.dart';
import 'state.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The publishable key is safe to ship: Row Level Security controls access.
  await Supabase.initialize(
    url: 'https://wmadmpxvvbjzesroviyp.supabase.co',
    anonKey: 'sb_publishable_afwF3oVbUVKmqT95ahqnrg_WJxZgErU',
  );
  final app = AppState(SupabaseApi(), await SharedPreferences.getInstance());
  app.openShop = (id) => navigator.currentState?.push(MaterialPageRoute<void>(builder: (_) => ShopPage(app, id)));
  runApp(SortedApp(app));
  await app.start();
  await startPush(app);
}

class SortedApp extends StatelessWidget {
  const SortedApp(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) => Live(
        app,
        (_) => MaterialApp(
          title: 'SORTED',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: messenger,
          navigatorKey: navigator,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: app.themeMode,
          home: Live(app, (_) {
            if (app.loading) {
              return const Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Logo(size: 34), SizedBox(height: 20), CircularProgressIndicator()])));
            }
            if (app.recovering) return NewPasswordScreen(app);
            if (app.me == null && !app.guest) return AuthScreen(app);
            return app.isOwner ? SellerShell(app) : BuyerShell(app);
          }),
        ),
      );
}
