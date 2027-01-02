import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

typedef Rec = Map<String, dynamic>;

enum AuthSignal { signedIn, signedOut, recovery }

const redirectUrl = 'com.sortedindia.app://login-callback';

/// Everything the app needs from the backend, so tests can replace it.
abstract class Api {
  String? get userId;
  Stream<AuthSignal> get auth;
  Future<List<Rec>> select(String table, {bool newestFirst = true});
  Future<Rec?> profile(String id);
  Future<void> signIn(String email, String password);
  /// Returns true when the user still has to confirm their email.
  Future<bool> signUp(String email, String password, Rec data);
  Future<void> sendReset(String email);
  Future<void> updatePassword(String password);
  Future<void> signOut();
  Future<dynamic> rpc(String name, Rec params);
  Future<void> insert(String table, Rec row);
  Future<void> update(String table, String id, Rec row);
  Future<void> delete(String table, String id);
  Future<void> clearNotifications();
  Future<void> removeStockAlert(String itemId);
  Future<String> upload(Uint8List bytes);
  void subscribe(void Function() onChange);
  /// Papers go to a private store; returns the path there.
  Future<String> uploadDoc(Uint8List bytes);
  Future<Uint8List> downloadDoc(String path);
  Future<void> saveDoc(Rec row);
  Future<void> saveVehicleDoc(Rec row);
}

class Denied implements Exception {
  @override
  String toString() => 'permission-denied';
}

class SupabaseApi implements Api {
  SupabaseClient get sb => Supabase.instance.client;

  @override
  String? get userId => sb.auth.currentUser?.id;

  @override
  Stream<AuthSignal> get auth => sb.auth.onAuthStateChange.expand((s) => switch (s.event) {
        AuthChangeEvent.passwordRecovery => [AuthSignal.recovery],
        AuthChangeEvent.signedIn => [AuthSignal.signedIn],
        AuthChangeEvent.signedOut => [AuthSignal.signedOut],
        _ => <AuthSignal>[],
      });

  @override
  Future<List<Rec>> select(String table, {bool newestFirst = true}) async {
    final q = sb.from(table).select();
    if (table == 'categories' || table == 'handover_codes' || table == 'business_docs' || table == 'vehicle_docs') return List<Rec>.from(await q);
    return List<Rec>.from(await q.order('created_at', ascending: !newestFirst));
  }

  @override
  Future<Rec?> profile(String id) => sb.from('profiles').select().eq('id', id).maybeSingle();

  @override
  Future<void> signIn(String email, String password) =>
      sb.auth.signInWithPassword(email: email, password: password);

  @override
  Future<bool> signUp(String email, String password, Rec data) async {
    final r = await sb.auth.signUp(email: email, password: password, data: data, emailRedirectTo: redirectUrl);
    if (r.user != null && (r.user!.identities?.isEmpty ?? false)) {
      throw const AuthException('Email already registered', code: 'user_already_exists');
    }
    return r.session == null;
  }

  @override
  Future<void> sendReset(String email) => sb.auth.resetPasswordForEmail(email, redirectTo: redirectUrl);

  @override
  Future<void> updatePassword(String password) => sb.auth.updateUser(UserAttributes(password: password));

  @override
  Future<void> signOut() => sb.auth.signOut();

  @override
  Future<dynamic> rpc(String name, Rec params) => sb.rpc(name, params: params);

  @override
  Future<void> insert(String table, Rec row) => sb.from(table).insert(row);

  // Row Level Security can silently match no row, so ask for the changed rows back.
  @override
  Future<void> update(String table, String id, Rec row) async {
    final r = await sb.from(table).update(row).eq('id', id).select('id');
    if (r.isEmpty) throw Denied();
  }

  @override
  Future<void> delete(String table, String id) async {
    final r = await sb.from(table).delete().eq('id', id).select('id');
    if (r.isEmpty) throw Denied();
  }

  @override
  Future<void> removeStockAlert(String itemId) async => await sb.from('stock_alerts').delete().eq('user_id', userId!).eq('item_id', itemId);

  @override
  Future<void> clearNotifications() async {
    if (userId != null) await sb.from('notifications').delete().eq('user_id', userId!);
  }

  @override
  Future<String> upload(Uint8List bytes) async {
    final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await sb.storage.from('photos').uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    return sb.storage.from('photos').getPublicUrl(path);
  }

  @override
  Future<String> uploadDoc(Uint8List bytes) async {
    final path = '$userId/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await sb.storage.from('documents').uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    return path;
  }

  @override
  Future<Uint8List> downloadDoc(String path) => sb.storage.from('documents').download(path);

  @override
  Future<void> saveDoc(Rec row) async {
    final r = await sb.from('business_docs').upsert(row, onConflict: 'business_id,kind').select('id');
    if (r.isEmpty) throw Denied();
  }

  @override
  Future<void> saveVehicleDoc(Rec row) async {
    final r = await sb.from('vehicle_docs').upsert(row, onConflict: 'item_id,kind').select('id');
    if (r.isEmpty) throw Denied();
  }

  @override
  void subscribe(void Function() onChange) {
    sb
        .channel('sorted')
        .onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', callback: (_) => onChange())
        .subscribe();
  }
}
