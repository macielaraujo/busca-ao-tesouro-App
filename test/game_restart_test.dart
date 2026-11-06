import 'dart:async';
import 'package:busca_ao_tesouro/game_controller.dart';
import 'package:busca_ao_tesouro/game_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/room_fakes.dart';

void main() {
  final now = DateTime.utc(2026, 11, 6, 18);
  late FakeRoomRepository repository;
  late MemoryRoomStore store;
  late GameController controller;
  setUp(() {
    repository = FakeRoomRepository()
      ..startedAt = now.subtract(const Duration(minutes: 5));
    store = MemoryRoomStore();
    controller = GameController(repository, store: store);
  });
  tearDown(() async {
    controller.dispose();
    await repository.events.close();
  });

  test(
    'encerrar e criar outra sala zera o tempo mesmo com o mesmo gameId',
    () async {
      await controller.create();
      expect(controller.session!.elapsedAt(now), 300);
      expect(await controller.end(), isTrue);
      repository.startedAt = now;
      repository.code = 'CD4M8R';
      await controller.create();
      await controller.restore();
      expect(controller.session!.elapsedAt(now), 0);
      expect(controller.roomCode, 'CD4M8R');
      expect(repository.stateRequests, 0);
    },
  );

  test('restauração atrasada não sobrescreve a sala nova', () async {
    final old = repository.snapshot();
    store.saved = repository.access(RoomRole.organizer);
    final response = Completer<GameSession>();
    repository.pendingState = response.future;
    final restoration = controller.restore();
    await Future<void>.delayed(Duration.zero);
    await controller.clear();
    repository.startedAt = now;
    repository.code = 'CD4M8R';
    await controller.create();
    response.complete(old);
    await restoration;
    expect(controller.roomCode, 'CD4M8R');
    expect(controller.session!.elapsedAt(now), 0);
  });

  test(
    'eventos de outra sala ou início antigo não substituem a partida',
    () async {
      repository.startedAt = now;
      await controller.create();
      for (final event in [
        {'roomCode': 'ZZZZZZ', 'startedAt': now.toIso8601String()},
        {
          'roomCode': 'AB3K7P',
          'startedAt': now
              .subtract(const Duration(minutes: 5))
              .toIso8601String(),
        },
      ]) {
        repository.events.add({
          'type': 'GAME_STATE',
          'game': {
            'gameId': 'game-001',
            'status': 'RUNNING',
            'total': 3,
            ...event,
          },
        });
        expect(controller.session!.elapsedAt(now), 0);
        expect(controller.roomCode, 'AB3K7P');
      }
    },
  );
}
