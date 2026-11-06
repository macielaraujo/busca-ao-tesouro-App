import 'dart:async';
import 'package:flutter/foundation.dart';
import 'game_domain.dart';
import 'room_store.dart';

class GameController extends ChangeNotifier {
  GameController(this._repository, {RoomStore? store})
    : _store = store ?? const SecureRoomStore();
  final GameRepository _repository;
  final RoomStore _store;
  GameSession? session;
  RoomAccess? access;
  bool get isOrganizer => access?.role == RoomRole.organizer;
  String? get roomCode => access?.code;
  List<Checkpoint> history = const [];
  SocketStatus socketStatus = SocketStatus.disconnected;
  bool loading = false;
  String? error;
  StreamSubscription<Map<String, dynamic>>? _socket;
  Timer? _reconnect;
  int _attempt = 0, _revision = 0, _connection = 0;

  Future<void> create() => _enter(_repository.createRoom);
  Future<void> join(String code) async {
    final normalized = code.trim().toUpperCase();
    if (!RegExp(r'^[A-Z2-9]{6}$').hasMatch(normalized)) {
      error = 'Informe o código de 6 caracteres da sala.';
      notifyListeners();
      return;
    }
    await _enter(() => _repository.joinRoom(normalized));
  }

  Future<void> _enter(Future<RoomSession> Function() request) async {
    if (loading) return;
    final revision = ++_revision;
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _disconnect();
      if (revision != _revision) return;
      final room = await request();
      if (revision != _revision) return;
      if (room.game.gameId.isEmpty ||
          room.game.roomCode != room.access.code ||
          (room.game.status != GameStatus.running &&
              room.game.status != GameStatus.finished)) {
        throw StateError('A sala ainda não está disponível. Tente novamente.');
      }
      access = room.access;
      session = room.game;
      try {
        await _store.write(room.access);
      } catch (_) {
        error =
            'A sala foi aberta, mas não foi possível salvar o acesso neste celular. Mantenha o app aberto.';
      }
      if (revision != _revision) return;
      _loadDetails();
      _connect();
    } on StateError catch (exception) {
      if (revision == _revision) error = exception.message;
    } catch (_) {
      if (revision == _revision) {
        error =
            'Não foi possível acessar a sala. Confira sua conexão e tente novamente.';
      }
    } finally {
      if (revision == _revision) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> restore() async {
    if (session != null || loading) return;
    final revision = _revision;
    loading = true;
    notifyListeners();
    try {
      final saved = await _store.read();
      if (revision != _revision || saved == null) return;
      final restored = await _repository.state(saved);
      if (revision != _revision) return;
      if (restored.roomCode != saved.code ||
          restored.status == GameStatus.idle) {
        await clear(
          message:
              'A sala anterior foi encerrada. Crie ou entre em outra sala.',
        );
        return;
      }
      access = saved;
      session = restored;
      _loadDetails();
      _connect();
    } on RoomUnavailable catch (exception) {
      if (revision == _revision) await clear(message: exception.message);
    } on StateError catch (exception) {
      if (revision == _revision) error = exception.message;
    } catch (_) {
      if (revision == _revision) {
        error = 'Não foi possível recuperar a sala. Tente novamente.';
      }
    } finally {
      if (revision == _revision) {
        loading = false;
        notifyListeners();
      }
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
    final current = access;
    if (current == null) return;
    final connection = ++_connection;
    _socket?.cancel();
    socketStatus = _attempt == 0
        ? SocketStatus.connecting
        : SocketStatus.reconnecting;
    notifyListeners();
    _socket = _repository
        .watch(current)
        .listen(
          (event) {
            if (connection == _connection) _process(event);
          },
          onError: (_) {
            if (connection == _connection) _retry();
          },
          onDone: () {
            if (connection == _connection) _retry();
          },
        );
  }

  void _process(Map<String, dynamic> event) {
    final type = event['type']?.toString().toUpperCase();
    if (type == 'ROOM_CLOSED') {
      if (event['roomCode'] == roomCode) {
        unawaited(
          clear(
            message:
                'O organizador encerrou a sala. Você pode entrar em outro jogo.',
          ),
        );
      }
      return;
    }
    socketStatus = type == 'SOCKET_DISCONNECTED'
        ? SocketStatus.reconnecting
        : SocketStatus.connected;
    _attempt = 0;
    if (type == 'GAME_STATE') {
      final next = GameSession.fromJson(asMap(event['game'] ?? event));
      if (next.roomCode != roomCode) return;
      final previousStart = session?.startedAt;
      if (previousStart != null &&
          next.startedAt != null &&
          next.startedAt!.isBefore(previousStart)) {
        return;
      }
      session = next;
      _loadDetails();
    }
    notifyListeners();
  }

  void _retry() {
    if (access == null) return;
    socketStatus = SocketStatus.reconnecting;
    notifyListeners();
    _reconnect?.cancel();
    final seconds = 1 << _attempt.clamp(0, 3);
    _attempt++;
    _reconnect = Timer(Duration(seconds: seconds), () async {
      final current = access;
      final revision = _revision;
      if (current == null) return;
      try {
        final latest = await _repository.state(current);
        if (revision != _revision) return;
        session = latest;
        _loadDetails();
      } on RoomUnavailable catch (exception) {
        if (revision == _revision) await clear(message: exception.message);
        return;
      } catch (_) {
        /* O Socket.IO continua tentando recuperar a conexão. */
      }
      if (revision == _revision) _connect();
    });
  }

  Future<void> clear({String? message}) async {
    final revision = ++_revision;
    session = null;
    access = null;
    history = const [];
    socketStatus = SocketStatus.disconnected;
    loading = false;
    error = message;
    await _disconnect();
    try {
      await _store.clear();
    } catch (_) {
      if (revision == _revision) {
        error =
            'Não foi possível remover o acesso salvo. Tente sair novamente.';
      }
    }
    if (revision == _revision) notifyListeners();
  }

  Future<void> _disconnect() async {
    ++_connection;
    final socket = _socket;
    _socket = null;
    _reconnect?.cancel();
    _reconnect = null;
    _attempt = 0;
    await socket?.cancel();
  }

  Future<bool> end() async {
    final current = access;
    if (current == null || !isOrganizer) {
      error = 'Somente o organizador pode encerrar a sala.';
      notifyListeners();
      return false;
    }
    final revision = ++_revision;
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _repository.endRoom(current);
      if (revision == _revision) await clear();
      return true;
    } on StateError catch (exception) {
      if (revision == _revision) error = exception.message;
      return false;
    } catch (_) {
      if (revision == _revision) {
        error = 'Não foi possível encerrar a sala. Tente novamente.';
      }
      return false;
    } finally {
      if (revision == _revision) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    ++_revision;
    ++_connection;
    _socket?.cancel();
    _reconnect?.cancel();
    super.dispose();
  }
}
