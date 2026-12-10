import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

// Client ID Web bersifat publik; ganti saat build: --dart-define=GOOGLE_WEB_CLIENT_ID=...
const google_web_client_id = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
  defaultValue: '615953415901-ar7i0qs06ip7be92o500pc1tqf068evm.apps.googleusercontent.com',
);

/// Tempat token sesi disimpan; tes memakai versi di memori.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class PrefsTokenStore implements TokenStore {
  static const key = 'session';

  @override
  Future<String?> read() async => (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String value) async => (await SharedPreferences.getInstance()).setString(key, value);

  @override
  Future<void> clear() async => (await SharedPreferences.getInstance()).remove(key);
}

class SecureTokenStore implements TokenStore {
  static const key = 'session';
  final storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => storage.read(key: key);

  @override
  Future<void> write(String value) => storage.write(key: key, value: value);

  @override
  Future<void> clear() => storage.delete(key: key);
}

class AuthUser {
  const AuthUser({required this.id, required this.email, this.name, this.picture, this.username});

  factory AuthUser.from_json(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String,
    email: json['email'] as String,
    name: json['name'] as String?,
    picture: json['picture'] as String?,
    username: json['username'] as String?,
  );

  final String id;
  final String email;
  final String? name;
  final String? picture;
  final String? username;

  Map<String, dynamic> to_json() => {'id': id, 'email': email, 'name': name, 'picture': picture, 'username': username};

  /// Nama di sidebar: username kalau diisi, selain itu nama Google, selain itu awal email.
  String get display_name {
    final chosen = (username ?? '').trim();
    if (chosen.isNotEmpty) return chosen;
    final google = (name ?? '').trim();
    if (google.isNotEmpty) return google;
    return email.split('@').first;
  }

  String get first_name {
    final words = (name ?? '').trim().split(RegExp(r'\s+'));
    if (words.first.isNotEmpty) return words.first;
    return email.split('@').first;
  }
}

/// Sesi login Google. Token sesi milik server sendiri, dikirim sebagai `Authorization: Bearer` oleh [Api].
class Auth {
  Auth(this.store);

  static Auth instance = Auth(kIsWeb ? PrefsTokenStore() : SecureTokenStore());

  final TokenStore store;
  final user = ValueNotifier<AuthUser?>(null);
  String? token;

  bool get signed_in => token != null;

  /// Membaca sesi yang tersimpan, lalu memeriksanya ke server tanpa ditunggu. Tanpa jaringan sesi tetap dipakai.
  Future<void> restore() async {
    String? saved;
    try {
      saved = await store.read();
    } catch (_) {
      return;
    }
    if (saved == null) return;
    try {
      final data = jsonDecode(saved) as Map<String, dynamic>;
      token = data['token'] as String;
      user.value = AuthUser.from_json(data['user'] as Map<String, dynamic>);
    } catch (_) {
      await clear_session();
      return;
    }
    unawaited(refresh());
  }

  Future<void> refresh() async {
    final sent = token;
    if (sent == null) return;
    try {
      final data = await Api.get('/auth/me') as Map<String, dynamic>;
      if (token != sent) return;
      user.value = AuthUser.from_json(data['user'] as Map<String, dynamic>);
      await _save();
    } catch (_) {}
  }

  /// Menukar ID token Google dengan sesi. Mengembalikan `claimed`, `created`, atau `kept_existing`.
  Future<String> sign_in_with_id_token(String id_token, String platform) async {
    final data = await Api.post(
      '/auth/google',
      {'id_token': id_token, 'platform': platform},
      {if (Api.client_id.isNotEmpty) 'X-Client-Id': Api.client_id},
      false,
    ) as Map<String, dynamic>;
    token = data['token'] as String;
    user.value = AuthUser.from_json(data['user'] as Map<String, dynamic>);
    await _save();
    return data['claim'] as String;
  }

  Future<void> sign_out() async {
    if (token != null) {
      try {
        await Api.post('/auth/logout', {});
      } catch (_) {}
    }
    await Google.sign_out();
    await clear_session();
  }

  /// Server hanya mengizinkan ini untuk sesi yang dibuat kurang dari 10 menit lalu (403 kalau tidak).
  Future<void> delete_account() async {
    await Api.post('/auth/account/delete', {'confirm': 'DELETE'});
    await Google.sign_out();
    await clear_session();
  }

  /// Kosong menghapus username sehingga nama Google dipakai lagi.
  Future<void> save_username(String username) async {
    final data = await Api.patch('/auth/me', {'username': username}) as Map<String, dynamic>;
    user.value = AuthUser.from_json(data['user'] as Map<String, dynamic>);
    await _save();
  }

  /// Dipanggil [Api] saat server menolak token yang dikirim (401).
  void expired(String sent) {
    if (token == sent) unawaited(clear_session());
  }

  Future<void> clear_session() async {
    token = null;
    user.value = null;
    try {
      await store.clear();
    } catch (_) {}
  }

  Future<void> _save() async {
    final current = user.value;
    if (token == null || current == null) return;
    try {
      await store.write(jsonEncode({'token': token, 'user': current.to_json()}));
    } catch (_) {}
  }
}

/// Paket google_sign_in hanya disentuh lewat sini, dan baru diinisialisasi saat tombol Google pertama tampil.
class Google {
  static Future<void>? _ready;

  static String get platform => kIsWeb ? 'web' : 'android';

  // web: clientId (serverClientId tidak boleh diisi); Android: Client ID Web sebagai serverClientId agar idToken terbit
  static Future<void> ready() => _ready ??= GoogleSignIn.instance.initialize(
    clientId: kIsWeb ? google_web_client_id : null,
    serverClientId: kIsWeb ? null : google_web_client_id,
  );

  static Future<void> sign_out() async {
    if (_ready == null) return;
    try {
      await _ready;
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
