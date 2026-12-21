import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Staff numbers signed in before the app asked for a customer session still
/// hold a staff-role token. The splash screen signs those out once so the next
/// sign-in gets a customer session; this flag keeps it to once, so a server
/// that doesn't issue customer sessions yet can't cause a sign-out every launch.
class CustomerSessionUpgrade {
  static const _key = 'customer_session_upgrade_v1';
  static const _storage = FlutterSecureStorage();

  static Future<bool> isDone() async {
    try {
      return await _storage.read(key: _key) == 'true';
    } catch (_) {
      return true;
    }
  }

  static Future<void> markDone() async {
    try {
      await _storage.write(key: _key, value: 'true');
    } catch (_) {}
  }
}
