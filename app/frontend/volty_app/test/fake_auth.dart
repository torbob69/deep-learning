import 'package:volty_app/data/auth.dart';

class MemoryTokenStore implements TokenStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;

  @override
  Future<void> clear() async => value = null;
}

const test_user = AuthUser(id: 'u1', email: 'ana@example.com', name: 'Ana Putri', picture: null);

Auth signed_out_auth() => Auth(MemoryTokenStore());

Auth signed_in_auth() {
  final auth = signed_out_auth();
  auth.token = 'session-token';
  auth.user.value = test_user;
  return auth;
}
