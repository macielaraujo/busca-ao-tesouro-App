import 'dart:async';
import 'package:busca_ao_tesouro/game_domain.dart';
import 'package:busca_ao_tesouro/room_store.dart';

class MemoryRoomStore implements RoomStore {
  RoomAccess? saved;
  @override
  Future<RoomAccess?> read() async => saved;
  @override
  Future<void> write(RoomAccess access) async {
    saved = access;
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
}

class FakeRoomRepository implements GameRepository {
  DateTime startedAt = DateTime.utc(2026, 11, 6, 18);
  String code = 'AB3K7P';
  int creates = 0, joins = 0, ends = 0, stateRequests = 0;
  Future<GameSession>? pendingState;
  final events = StreamController<Map<String, dynamic>>.broadcast(sync: true);
  RoomAccess access(RoomRole role) =>
      RoomAccess(code: code, token: '${role.name}-test', role: role);
  GameSession snapshot() => GameSession.fromJson({
    'gameId': 'game-001',
    'roomCode': code,
    'status': 'RUNNING',
    'startedAt': startedAt.toIso8601String(),
    'total': 3,
  });
  @override
  Future<RoomSession> createRoom() async {
    creates++;
    return RoomSession(access: access(RoomRole.organizer), game: snapshot());
  }

  @override
  Future<RoomSession> joinRoom(String code) async {
    joins++;
    if (code != this.code) {
      throw RoomUnavailable('Sala não encontrada ou encerrada.');
    }
    return RoomSession(access: access(RoomRole.participant), game: snapshot());
  }

  @override
  Future<GameSession> state(RoomAccess access) {
    stateRequests++;
    return pendingState ?? Future.value(snapshot());
  }

  @override
  Future<void> endRoom(RoomAccess access) async {
    ends++;
  }

  @override
  Stream<Map<String, dynamic>> watch(RoomAccess access) => events.stream;
}
