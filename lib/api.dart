import 'package:supabase_flutter/supabase_flutter.dart';

typedef Rec = Map<String, dynamic>;

/// Everything the app needs from the backend, so tests can replace it.
/// Every admin_* function checks on the server that the caller is an admin.
abstract class Api {
  String? get userId;
  Future<void> signIn(String email, String password);
  Future<void> signOut();
  Future<String?> role(String id);
  Future<dynamic> rpc(String name, [Rec params = const {}]);
  Future<List<Rec>> categories();
  Future<List<Rec>> items(String businessId);
  Future<List<Rec>> notifications();
  Future<void> markRead(String id);
  void subscribe(void Function() onChange);

  /// A link to a seller's private paper that stops working after 10 minutes.
  Future<String> docUrl(String path);
}

class SupabaseApi implements Api {
  SupabaseClient get sb => Supabase.instance.client;

  @override
  String? get userId => sb.auth.currentUser?.id;
  @override
  Future<void> signIn(String email, String password) => sb.auth.signInWithPassword(email: email, password: password);
  @override
  Future<void> signOut() => sb.auth.signOut();
  @override
  Future<String?> role(String id) async => (await sb.from('profiles').select('role').eq('id', id).maybeSingle())?['role'] as String?;
  @override
  Future<dynamic> rpc(String name, [Rec params = const {}]) => sb.rpc(name, params: params);
  @override
  Future<List<Rec>> categories() async => List<Rec>.from(await sb.from('categories').select().order('name'));
  @override
  Future<List<Rec>> items(String businessId) async => List<Rec>.from(await sb.from('items').select().eq('business_id', businessId));
  @override
  Future<List<Rec>> notifications() async =>
      List<Rec>.from(await sb.from('notifications').select().eq('user_id', userId!).order('created_at', ascending: false).limit(50));
  @override
  Future<void> markRead(String id) async => await sb.from('notifications').update({'read': true}).eq('id', id);
  @override
  Future<String> docUrl(String path) => sb.storage.from('documents').createSignedUrl(path, 600);
  @override
  void subscribe(void Function() onChange) {
    sb.channel('admin').onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', callback: (_) => onChange()).subscribe();
  }
}
