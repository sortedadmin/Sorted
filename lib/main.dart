import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'home.dart';
import 'push.dart';
import 'state.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The publishable key is safe to ship: the server checks who is an admin.
  await Supabase.initialize(
    url: 'https://wmadmpxvvbjzesroviyp.supabase.co',
    anonKey: 'sb_publishable_afwF3oVbUVKmqT95ahqnrg_WJxZgErU',
  );
  final app = AdminState(SupabaseApi());
  runApp(AdminApp(app));
  await app.start();
  await startPush(app);
}

class AdminApp extends StatelessWidget {
  const AdminApp(this.app, {super.key});
  final AdminState app;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Sorted Admin',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messenger,
        navigatorKey: navigator,
        theme: theme(),
        home: Live(app, (_) {
          if (app.loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
          return app.signedIn ? Shell(app) : LoginScreen(app);
        }),
      );
}
