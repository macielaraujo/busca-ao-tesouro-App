import 'dart:async';
import 'package:dio/dio.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

enum GameStatus { idle, running, finished, error }

enum SocketStatus { disconnected, connecting, connected, reconnecting, error }

enum RoomRole { organizer, participant }

class RoomUnavailable extends StateError {
  RoomUnavailable(super.message);
}

class RoomAccess {
  const RoomAccess({
    required this.code,
    required this.token,
    required this.role,
  });
  final String code;
  final String token;
  final RoomRole role;
  Map<String, dynamic> toJson() => {
    'roomCode': code,
    'accessToken': token,
    'role': role.name,
  };
  factory RoomAccess.fromJson(Map<String, dynamic> json) {
    final code = json['roomCode']?.toString() ?? '';
    final token = json['accessToken']?.toString() ?? '';
    if (!RegExp(r'^[A-Z2-9]{6}$').hasMatch(code) ||
        token.isEmpty ||
        !['organizer', 'participant'].contains(json['role'])) {
      throw const FormatException('Acesso à sala inválido.');
    }
    return RoomAccess(
      code: code,
      token: token,
      role: json['role'] == 'organizer'
          ? RoomRole.organizer
          : RoomRole.participant,
    );
  }
}

class RoomSession {
  const RoomSession({required this.access, required this.game});
  final RoomAccess access;
  final GameSession game;
  factory RoomSession.fromJson(Map<String, dynamic> json) => RoomSession(
    access: RoomAccess.fromJson(json),
    game: GameSession.fromJson(asMap(json['game'])),
  );
}

enum ProximityLevel { veryFar, far, approaching, near, veryNear, hot }

class AppConfig {
  const AppConfig._();
  static const baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://busca-ao-tesouro-servidor.onrender.com',
  );
  static const socketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: baseUrl,
  );
  // Permite aguardar a inicialização do backend hospedado.
  static const requestTimeout = Duration(seconds: 90);
}

class GameSession {
  const GameSession({
    required this.gameId,
    required this.status,
    required this.currentCheckpoint,
    required this.totalCheckpoints,
    required this.completedCheckpoints,
    required this.currentHint,
    required this.elapsedSeconds,
    this.startedAt,
    this.finishedAt,
    this.roomCode,
  });
  final String gameId;
  final GameStatus status;
  final int currentCheckpoint;
  final int totalCheckpoints;
  final List<int> completedCheckpoints;
  final String currentHint;
  final int elapsedSeconds;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final String? roomCode;

  /// Tempo total da partida, inclusive enquanto o app está em segundo plano.
  int elapsedAt(DateTime now) {
    if (status != GameStatus.running || startedAt == null) {
      return elapsedSeconds;
    }
    return now.difference(startedAt!).inSeconds.clamp(0, 1 << 31);
  }

  int get remaining => (totalCheckpoints - completedCheckpoints.length).clamp(
    0,
    totalCheckpoints,
  );
  double get progress => totalCheckpoints == 0
      ? 0
      : completedCheckpoints.length / totalCheckpoints;
  factory GameSession.fromJson(Map<String, dynamic> json) => GameSession(
    gameId: json['gameId']?.toString() ?? '',
    roomCode: json['roomCode']?.toString(),
    status: gameStatus(json['status']?.toString()),
    currentCheckpoint: asInt(
      json['activeCheckpointId'] ?? json['currentCheckpoint'],
    ),
    totalCheckpoints: asInt(json['total'] ?? json['totalCheckpoints']),
    completedCheckpoints:
        ((json['completed'] ?? json['completedCheckpoints']) as List? ??
                const [])
            .map(asInt)
            .toList(growable: false),
    currentHint:
        json['clue']?.toString() ?? json['currentHint']?.toString() ?? '',
    elapsedSeconds: json['elapsedSeconds'] != null
        ? asInt(json['elapsedSeconds']).clamp(0, 1 << 31)
        : _elapsedSeconds(
            json['startedAt'],
            json['finishedAt'] ?? json['completedAt'] ?? json['endedAt'],
          ),
    startedAt: DateTime.tryParse(json['startedAt']?.toString() ?? ''),
    finishedAt: DateTime.tryParse(
      (json['finishedAt'] ?? json['completedAt'] ?? json['endedAt'])
              ?.toString() ??
          '',
    ),
  );
}

class Checkpoint {
  const Checkpoint({required this.id, required this.hint, this.completedAt});
  final int id;
  final String hint;
  final DateTime? completedAt;
  factory Checkpoint.fromJson(Map<String, dynamic> json) => Checkpoint(
    id: asInt(json['checkpointId'] ?? json['id']),
    hint: json['hint']?.toString() ?? '',
    completedAt: DateTime.tryParse(json['completedAt']?.toString() ?? ''),
  );
}

int asInt(dynamic value) => value is int ? value : int.tryParse('$value') ?? 0;
GameStatus gameStatus(String? status) => switch (status?.toUpperCase()) {
  'RUNNING' => GameStatus.running,
  'COMPLETED' => GameStatus.finished,
  'FINISHED' => GameStatus.finished,
  'FINAL_STAGE' => GameStatus.finished,
  'ERROR' => GameStatus.error,
  _ => GameStatus.idle,
};

class RadarReading {
  const RadarReading({
    required this.rawRssi,
    required this.filteredRssi,
    required this.proximity,
  });
  final int rawRssi;
  final double filteredRssi;
  final ProximityLevel proximity;
}

class RssiFilter {
  RssiFilter({this.alpha = .25});
  final double alpha;
  double? _last;
  double update(int current) => _last = _last == null
      ? current.toDouble()
      : alpha * current + (1 - alpha) * _last!;
  void reset() => _last = null;
}

ProximityLevel proximityFor(double rssi) {
  if (rssi > -50) return ProximityLevel.hot;
  if (rssi >= -59) return ProximityLevel.veryNear;
  if (rssi >= -69) return ProximityLevel.near;
  if (rssi >= -79) return ProximityLevel.approaching;
  if (rssi >= -89) return ProximityLevel.far;
  return ProximityLevel.veryFar;
}

abstract class GameRepository {
  Future<RoomSession> createRoom();
  Future<RoomSession> joinRoom(String code);
  Future<void> endRoom(RoomAccess access);
  Future<GameSession> state(RoomAccess access);
  Stream<Map<String, dynamic>> watch(RoomAccess access);
}

class ApiGameRepository implements GameRepository {
  ApiGameRepository({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: AppConfig.baseUrl,
              connectTimeout: AppConfig.requestTimeout,
              receiveTimeout: AppConfig.requestTimeout,
            ),
          );
  final Dio _dio;
  Options _options(RoomAccess access) =>
      Options(headers: {'Authorization': 'Bearer ${access.token}'});

  Future<T> _request<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on DioException catch (error) {
      final data = error.response?.data;
      if (data is Map && data['message'] is String) {
        if ([403, 404].contains(error.response?.statusCode)) {
          throw RoomUnavailable(data['message'] as String);
        }
        throw StateError(data['message'] as String);
      }
      if (error.response?.statusCode == 404) {
        throw StateError(
          'O servidor ainda não oferece salas. Atualize o servidor antes de usar esta versão.',
        );
      }
      throw StateError(
        'Não foi possível acessar a sala. Confira sua internet e tente novamente.',
      );
    }
  }

  @override
  Future<RoomSession> createRoom() => _request(
    () async =>
        RoomSession.fromJson(asMap((await _dio.post('/api/rooms')).data)),
  );
  @override
  Future<RoomSession> joinRoom(String code) => _request(
    () async => RoomSession.fromJson(
      asMap(
        (await _dio.post(
          '/api/rooms/join',
          data: {'code': code.trim().toUpperCase()},
        )).data,
      ),
    ),
  );
  @override
  Future<void> endRoom(RoomAccess access) => _request(() async {
    await _dio.post('/api/rooms/${access.code}/end', options: _options(access));
  });
  @override
  Future<GameSession> state(RoomAccess access) => _request(
    () async => GameSession.fromJson(
      asMap(
        (await _dio.get(
          '/api/rooms/${access.code}',
          options: _options(access),
        )).data,
      ),
    ),
  );

  @override
  Stream<Map<String, dynamic>> watch(RoomAccess access) {
    late io.Socket socket;
    late StreamController<Map<String, dynamic>> controller;
    controller = StreamController<Map<String, dynamic>>(
      onListen: () {
        socket = io.io(
          AppConfig.socketUrl,
          io.OptionBuilder()
              .setTransports(['websocket'])
              .setAuth({'code': access.code, 'token': access.token})
              .setTimeout(AppConfig.requestTimeout.inMilliseconds)
              .enableForceNew()
              .enableReconnection()
              .disableAutoConnect()
              .build(),
        );
        socket.onConnect((_) => controller.add({'type': 'SOCKET_CONNECTED'}));
        socket.on('game:state', (data) => controller.add(asMap(data)));
        socket.on(
          'room:closed',
          (data) => controller.add({'type': 'ROOM_CLOSED', ...asMap(data)}),
        );
        socket.onDisconnect(
          (_) => controller.add({'type': 'SOCKET_DISCONNECTED'}),
        );
        socket.onConnectError(
          (error) => controller.addError(error ?? 'socket connection error'),
        );
        socket.connect();
      },
      onCancel: () => socket.dispose(),
    );
    return controller.stream;
  }
}

int _elapsedSeconds(dynamic startedAt, dynamic finishedAt) {
  final start = DateTime.tryParse(startedAt?.toString() ?? '');
  final end = DateTime.tryParse(finishedAt?.toString() ?? '') ?? DateTime.now();
  return start == null ? 0 : end.difference(start).inSeconds.clamp(0, 1 << 31);
}

Map<String, dynamic> asMap(dynamic value) =>
    Map<String, dynamic>.from(value as Map);
