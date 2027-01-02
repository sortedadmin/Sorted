import 'package:flutter/material.dart';

import 'more.dart';
import 'shops.dart';
import 'state.dart';
import 'ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen(this.app, {super.key});
  final AdminState app;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController(), password = TextEditingController();
  bool busy = false;

  Future<void> login() async {
    setState(() => busy = true);
    try {
      await widget.app.login(email.text.trim(), password.text);
    } catch (e) {
      toast(friendlyError(e), error: true);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('SORTED Admin', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 24),
              TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Admin email')),
              const SizedBox(height: 12),
              TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password'), onSubmitted: (_) => login()),
              const SizedBox(height: 16),
              FilledButton(onPressed: busy ? null : login, child: Text(busy ? 'Signing in…' : 'Log In')),
            ]),
          ),
        ),
      );
}

/// Opens the screen a notification is about.
void openTarget(BuildContext context, AdminState app, String target, [String? vehicleShop]) {
  Navigator.of(context).popUntil((r) => r.isFirst);
  if (vehicleShop != null) {
    push(context, ShopDetail(app, vehicleShop));
  } else if (target == 'reports') {
    push(context, ReportsPage(app));
  } else {
    app.show(1);
  }
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage(this.app, {super.key});
  final AdminState app;
  @override
  Widget build(BuildContext context) => Live(app, (context) {
        return Scaffold(
          appBar: AppBar(title: const Text('Notifications')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (app.notifications.isEmpty) const Empty('No notifications yet.'),
            for (final n in app.notifications)
              Card(
                child: ListTile(
                  leading: n['read'] == true ? null : const Badge(),
                  title: Text('${n['title']}'),
                  subtitle: Text('${n['message']}\n${when(n['created_at'])}'),
                  onTap: () {
                    app.run(() => app.api.markRead('${n['id']}'));
                    openTarget(context, app, app.target(n), app.vehicleShop(n));
                  },
                ),
              ),
          ]),
        );
      });
}

class Shell extends StatefulWidget {
  const Shell(this.app, {super.key});
  final AdminState app;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  // Tabs are built on first visit and then kept, so going back is instant.
  final visited = <int>{};

  AdminState get app => widget.app;

  Widget page(int i) => switch (i) {
        0 => HomeTab(app, app.show),
        1 => ApprovalsTab(app),
        2 => ShopsTab(app),
        3 => OrdersTab(app),
        _ => MoreTab(app),
      };

  @override
  Widget build(BuildContext context) => Live(app, (context) {
        final tab = app.tab;
        visited.add(tab);
        final waiting = app.pending.length;
        return PopScope(
          canPop: tab == 0,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) app.show(0);
          },
          child: Scaffold(
            appBar: AppBar(title: Text(const ['SORTED Admin', 'Approvals', 'Shops', 'Orders', 'More'][tab]), actions: [
              IconButton(
                tooltip: 'Notifications',
                onPressed: () => push(context, NotificationsPage(app)),
                icon: Badge(isLabelVisible: app.unread > 0, label: Text('${app.unread}'), child: const Icon(Icons.notifications_none)),
              ),
            ]),
            body: IndexedStack(index: tab, children: [
              for (var i = 0; i < 5; i++) visited.contains(i) ? page(i) : const SizedBox.shrink(),
            ]),
            bottomNavigationBar: NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: app.show,
              destinations: [
                const NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
                NavigationDestination(icon: Badge(isLabelVisible: waiting > 0, label: Text('$waiting'), child: const Icon(Icons.fact_check_outlined)), label: 'Approvals'),
                const NavigationDestination(icon: Icon(Icons.storefront_outlined), label: 'Shops'),
                const NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Orders'),
                NavigationDestination(icon: Badge(isLabelVisible: app.openReports > 0, label: Text('${app.openReports}'), child: const Icon(Icons.menu)), label: 'More'),
              ],
            ),
          ),
        );
      });
}

class HomeTab extends StatelessWidget {
  const HomeTab(this.app, this.go, {super.key});
  final AdminState app;
  final void Function(int) go;
  @override
  Widget build(BuildContext context) {
    final o = app.overview;
    Widget stat(String label, String value, [VoidCallback? onTap, Color? color]) => Expanded(
          child: Panel(
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted(context), fontSize: 12)),
              FittedBox(child: Text(value, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: color))),
            ]),
          ),
        );
    Widget row(Widget a, Widget b) => Row(children: [a, const SizedBox(width: 12), b]);
    return RefreshIndicator(
      onRefresh: app.refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (app.loadFailed) ...[
          const Empty('Could not load. Check your connection.'),
          FilledButton(onPressed: app.refresh, child: const Text('Try again')),
        ],
        row(stat('Waiting approval', '${o['pending'] ?? '—'}', () => go(1), amber), stat('Open reports', '${o['reports'] ?? '—'}', () => push(context, ReportsPage(app)), rose)),
        row(stat('Orders today', '${o['orders_today'] ?? '—'}', () => go(3)), stat('Bookings today', '${o['bookings_today'] ?? '—'}', () => go(3))),
        row(stat('Sales today', o['sales_today'] == null ? '—' : money(o['sales_today']), () => push(context, SalesPage(app)), green), stat('Live shops', '${o['shops'] ?? '—'}', () => go(2))),
        row(stat('Buyers', '${o['buyers'] ?? '—'}', () => push(context, UsersPage(app))), stat('Sellers', '${o['sellers'] ?? '—'}', () => push(context, UsersPage(app)))),
      ]),
    );
  }
}
