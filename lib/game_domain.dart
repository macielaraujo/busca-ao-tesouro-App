import 'dart:async';
import 'package:dio/dio.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

enum GameStatus { idle, running, finished, error }

enum SocketStatus { disconnected, connecting, connected, reconnecting, error }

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
  static const adminToken = String.fromEnvironment('ADMIN_TOKEN');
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
  });
  final String gameId;
  final GameStatus status;
  final int currentCheckpoint;
  final int totalCheckpoints;
  final List<int> completedCheckpoints;
  final String currentHint;
  final int elapsedSeconds;
  final DateTime? startedAt;
  int get remaining => (totalCheckpoints - completedCheckpoints.length).clamp(
    0,
    totalCheckpoints,
  );
  double get progress => totalCheckpoints == 0
      ? 0
      : completedCheckpoints.length / totalCheckpoints;
  factory GameSession.fromJson(Map<String, dynamic> json) => GameSession(
    gameId: json['gameId']?.toString() ?? '',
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
    elapsedSeconds: _elapsedSeconds(json['startedAt']),
    startedAt: DateTime.tryParse(json['startedAt']?.toString() ?? ''),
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
  Future<GameSession> startGame();
  Future<void> endGame();
  Future<GameSession> state(String gameId);
  Stream<Map<String, dynamic>> watch(String gameId);
}

class ApiGameRepository implements GameRepository {
  ApiGameRepository({Dio? dio, String adminToken = AppConfig.adminToken})
    : _adminToken = adminToken,
      _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: AppConfig.baseUrl,
              connectTimeout: AppConfig.requestTimeout,
              receiveTimeout: AppConfig.requestTimeout,
            ),
          );
  final Dio _dio;
  final String _adminToken;

  Options _adminOptions() {
    if (_adminToken.trim().isEmpty) {
      throw StateError(
        'Configure ADMIN_TOKEN para iniciar ou encerrar partidas.',
      );
    }
    return Options(headers: {'x-admin-token': _adminToken});
  }

  @override
  Future<GameSession> startGame() async => GameSession.fromJson(
    asMap((await _dio.post('/api/game/start', options: _adminOptions())).data),
  );
  @override
  Future<void> endGame() async {
    await _dio.post('/api/game/end', options: _adminOptions());
  }

  @override
  Future<GameSession> state(String gameId) async =>
      GameSession.fromJson(asMap((await _dio.get('/api/game')).data));

  @override
  Stream<Map<String, dynamic>> watch(String gameId) {
    late io.Socket socket;
    late StreamController<Map<String, dynamic>> controller;
    controller = StreamController<Map<String, dynamic>>(
      onListen: () {
        socket = io.io(
          AppConfig.socketUrl,
          io.OptionBuilder()
              .setTransports(['websocket'])
              .setTimeout(AppConfig.requestTimeout.inMilliseconds)
              .enableForceNew()
              .enableReconnection()
              .disableAutoConnect()
              .build(),
        );
        socket.onConnect((_) => controller.add({'type': 'SOCKET_CONNECTED'}));
        socket.on('game:state', (data) => controller.add(asMap(data)));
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

int _elapsedSeconds(dynamic startedAt) {
  final start = DateTime.tryParse(startedAt?.toString() ?? '');
  return start == null
      ? 0
      : DateTime.now().difference(start).inSeconds.clamp(0, 1 << 31);
}

Map<String, dynamic> asMap(dynamic value) =>
    Map<String, dynamic>.from(value as Map);
