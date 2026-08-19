// lib/core/utils/storage_helper.dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
class StorageHelper {
  static const _storage = FlutterSecureStorage();

  static Future<void> saveAuthData({
    required String token,
    required Map<String, dynamic> user,
  }) async {
    await _storage.write(key: 'auth_token', value: token);

    // Always convert to String — this prevents the error
    final idValue = user['id']?.toString() ?? '';
    await _storage.write(key: 'user_id', value: idValue);

    await _storage.write(key: 'user_name', value: user['full_name']?.toString() ?? '');
    await _storage.write(key: 'user_identifier', value: user['identifier']?.toString() ?? '');
  }

  static Future<String?> getToken() async => await _storage.read(key: 'auth_token');
  static Future<String?> getUserId() async => await _storage.read(key: 'user_id');
  static Future<String?> getUserName() async => await _storage.read(key: 'user_name');

  static Future<void> clearAuthData() async => await _storage.deleteAll();

  static Future<dynamic> getUserIdentifier() async {}
}