import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'game_domain.dart';

abstract class RoomStore {
  Future<RoomAccess?> read();
  Future<void> write(RoomAccess access);
  Future<void> clear();
}

class SecureRoomStore implements RoomStore {
  const SecureRoomStore();
  static const _storage = FlutterSecureStorage();
  static const _key = 'active_room_v1';
  @override
  Future<RoomAccess?> read() async {
    final value = await _storage.read(key: _key);
    if (value == null) return null;
    final saved = asMap(jsonDecode(value));
    if (saved['server'] != AppConfig.baseUrl) return null;
    return RoomAccess.fromJson(asMap(saved['access']));
  }

  @override
  Future<void> write(RoomAccess access) => _storage.write(
    key: _key,
    value: jsonEncode({'server': AppConfig.baseUrl, 'access': access.toJson()}),
  );
  @override
  Future<void> clear() => _storage.delete(key: _key);
}
