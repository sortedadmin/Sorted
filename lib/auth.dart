import 'package:flutter/material.dart';

import 'state.dart';
import 'ui.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen(this.app, {super.key});
  final AppState app;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final name = TextEditingController(), email = TextEditingController(), mobile = TextEditingController(), pass = TextEditingController();
  bool signup = false, busy = false, good = false;
  String role = 'customer', message = '';

  @override
  void initState() {
    super.initState();
    if (widget.app.wantsShop) {
      widget.app.wantsShop = false;
      signup = true;
      role = 'owner';
    }
  }

  void say(String m, {bool ok = false}) {
    if (mounted) {
      setState(() {
        message = m;
        good = ok;
        busy = false;
      });
    }
  }

  Future<void> submit() async {
    final e = email.text.trim().toLowerCase();
    if (e.isEmpty || pass.text.isEmpty || (signup && (name.text.trim().isEmpty || mobile.text.trim().isEmpty))) {
      return say('Please fill in all fields.');
    }
    if (signup && pass.text.length < 6) return say('Password must be at least 6 characters.');
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (signup) {
        final confirm = await widget.app.api.signUp(e, pass.text, {'name': name.text.trim(), 'mobile': mobile.text.trim(), 'role': role});
        if (confirm) {
          if (mounted) setState(() => signup = false);
          return say('Check your email to confirm your account, then log in.', ok: true);
        }
      }
      await widget.app.login(e, pass.text);
      say('');
    } catch (err) {
      say(friendlyError(err));
    }
  }

  Future<void> forgot() async {
    final e = email.text.trim().toLowerCase();
    if (e.isEmpty) return say('Enter your email address above first.');
    setState(() => busy = true);
    try {
      await widget.app.api.sendReset(e);
      say('Password reset email sent. Open the newest one on this phone.', ok: true);
    } catch (err) {
      say(friendlyError(err));
    }
  }

  Widget field(TextEditingController c, String label, {bool hidden = false, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, obscureText: hidden, keyboardType: type, decoration: InputDecoration(labelText: label)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Center(child: Logo(size: 34)),
                Center(child: Text('Your neighborhood, sorted.', style: TextStyle(color: muted(context), fontWeight: FontWeight.w600))),
                const SizedBox(height: 24),
                SegmentedButton<bool>(
                  segments: const [ButtonSegment(value: false, label: Text('Log In')), ButtonSegment(value: true, label: Text('Sign Up'))],
                  selected: {signup},
                  onSelectionChanged: (s) => setState(() {
                    signup = s.first;
                    message = '';
                  }),
                ),
                const SizedBox(height: 16),
                if (signup) field(name, 'Full Name'),
                field(email, 'Email Address', type: TextInputType.emailAddress),
                if (signup) field(mobile, 'Mobile Number', type: TextInputType.phone),
                field(pass, 'Password', hidden: true),
                if (signup) ...[
                  const Text('Sign up as', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'customer', label: Text('Customer'), icon: Icon(Icons.person_outline)),
                      ButtonSegment(value: 'owner', label: Text('Business Owner'), icon: Icon(Icons.storefront)),
                    ],
                    selected: {role},
                    onSelectionChanged: (s) => setState(() => role = s.first),
                  ),
                  const SizedBox(height: 12),
                ] else
                  Align(alignment: Alignment.centerRight, child: TextButton(onPressed: busy ? null : forgot, child: const Text('Forgot password?'))),
                if (message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(message, textAlign: TextAlign.center, style: TextStyle(color: good ? accent(context) : const Color(0xFFF43F5E), fontWeight: FontWeight.w700)),
                  ),
                FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Please wait…' : (signup ? 'Create Account' : 'Log In'))),
                if (!signup) ...[
                  const SizedBox(height: 14),
                  OutlinedButton(onPressed: widget.app.browseAsGuest, child: const Text('Continue as Guest')),
                ],
              ]),
            ),
          ),
        ),
      );
}

class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen(this.app, {super.key});
  final AppState app;
  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final a = TextEditingController(), b = TextEditingController();
  String error = '';
  bool busy = false;

  Future<void> save() async {
    if (a.text.length < 6) return setState(() => error = 'Password must be at least 6 characters.');
    if (a.text != b.text) return setState(() => error = 'The two passwords do not match.');
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await widget.app.api.updatePassword(a.text);
      await widget.app.finishRecovery();
      toast('Password changed. Log in with your new password.');
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Center(child: Logo(size: 34)),
                const Center(child: Text('Set a new password', style: TextStyle(fontWeight: FontWeight.w700))),
                const SizedBox(height: 24),
                TextField(controller: a, obscureText: true, decoration: const InputDecoration(labelText: 'New Password')),
                const SizedBox(height: 12),
                TextField(controller: b, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm New Password')),
                const SizedBox(height: 12),
                if (error.isNotEmpty) Text(error, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFF43F5E), fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                FilledButton(onPressed: busy ? null : save, child: Text(busy ? 'Please wait…' : 'Save New Password')),
                TextButton(onPressed: widget.app.finishRecovery, child: const Text('Cancel')),
              ]),
            ),
          ),
        ),
      );
}
