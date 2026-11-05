import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_domain.dart';

class GameController extends ChangeNotifier {
  GameController(this._repository);
  final GameRepository _repository;
  GameSession? session;
  List<Checkpoint> history = const [];
  SocketStatus socketStatus = SocketStatus.disconnected;
  bool loading = false;
  String? error;
  StreamSubscription<Map<String, dynamic>>? _socket;
  Timer? _reconnect;
  int _attempt = 0;

  Future<void> start() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      session = await _repository.startGame();
      await (await SharedPreferences.getInstance()).setString(
        'gameId',
        session!.gameId,
      );
      _loadDetails();
      _connect();
    } on StateError catch (exception) {
      error = exception.message;
    } catch (_) {
      error =
          'Não foi possível iniciar a partida. Confira sua conexão com a internet e tente novamente.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> restore() async {
    final id = (await SharedPreferences.getInstance()).getString('gameId');
    if (id == null) return;
    loading = true;
    notifyListeners();
    try {
      session = await _repository.state(id);
      _loadDetails();
      _connect();
    } catch (_) {
      await clear();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void _loadDetails() {
    history =
        session?.completedCheckpoints
            .map((id) => Checkpoint(id: id, hint: 'Pista concluída'))
            .toList(growable: false) ??
        const [];
  }

  void _connect() {
    final current = session;
    if (current == null || current.status == GameStatus.finished) return;
    _socket?.cancel();
    socketStatus = _attempt == 0
        ? SocketStatus.connecting
        : SocketStatus.reconnecting;
    notifyListeners();
    _socket = _repository
        .watch(current.gameId)
        .listen(_process, onError: (_) => _retry(), onDone: _retry);
  }

  void _process(Map<String, dynamic> event) {
    socketStatus = SocketStatus.connected;
    _attempt = 0;
    final type = event['type']?.toString().toUpperCase();
    if (type == 'SOCKET_DISCONNECTED') {
      socketStatus = SocketStatus.reconnecting;
    } else if (type == 'GAME_STATE') {
      final payload = asMap(event['game'] ?? event);
      session = GameSession.fromJson(payload);
      _loadDetails();
    }
    notifyListeners();
  }

  void _retry() {
    if (session == null || session!.status == GameStatus.finished) return;
    socketStatus = SocketStatus.reconnecting;
    notifyListeners();
    _reconnect?.cancel();
    final seconds = 1 << _attempt.clamp(0, 3);
    _attempt++;
    _reconnect = Timer(Duration(seconds: seconds), _connect);
  }

  Future<void> clear() async {
    await _socket?.cancel();
    _reconnect?.cancel();
    session = null;
    history = const [];
    socketStatus = SocketStatus.disconnected;
    await (await SharedPreferences.getInstance()).remove('gameId');
    notifyListeners();
  }

  Future<bool> end() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _repository.endGame();
      await clear();
      return true;
    } on StateError catch (exception) {
      error = exception.message;
      return false;
    } catch (_) {
      error =
          'Não foi possível encerrar a partida. Confira sua conexão com a internet e tente novamente.';
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _socket?.cancel();
    _reconnect?.cancel();
    super.dispose();
  }
}
