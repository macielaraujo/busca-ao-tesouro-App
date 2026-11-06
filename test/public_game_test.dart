import 'package:busca_ao_tesouro/game_controller.dart';
import 'package:busca_ao_tesouro/game_domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/room_fakes.dart';

void main() {
  late FakeRoomRepository repository;
  late MemoryRoomStore store;
  late GameController controller;
  setUp(() {
    repository = FakeRoomRepository();
    store = MemoryRoomStore();
    controller = GameController(repository, store: store);
  });
  tearDown(() async {
    controller.dispose();
    await repository.events.close();
  });

  test('mesmo app cria como organizador e entra como participante', () async {
    await controller.create();
    expect(controller.isOrganizer, isTrue);
    expect(controller.roomCode, 'AB3K7P');
    expect(store.saved!.role, RoomRole.organizer);
    await controller.clear();
    await controller.join(' ab3k7p ');
    expect(controller.isOrganizer, isFalse);
    expect(store.saved!.role, RoomRole.participant);
    expect(repository.creates, 1);
    expect(repository.joins, 1);
  });

  test(
    'participante não encerra, e sair não envia comando ao servidor',
    () async {
      await controller.join('AB3K7P');
      expect(await controller.end(), isFalse);
      expect(controller.error, contains('Somente o organizador'));
      expect(repository.ends, 0);
      await controller.clear();
      expect(controller.session, isNull);
      expect(store.saved, isNull);
      expect(repository.ends, 0);
    },
  );

  test(
    'código inválido não consulta rede e código desconhecido mostra mensagem',
    () async {
      await controller.join('a');
      expect(repository.joins, 0);
      expect(controller.error, contains('6 caracteres'));
      await controller.join('ZZZZZZ');
      expect(controller.session, isNull);
      expect(controller.error, contains('Sala não encontrada'));
      expect(controller.loading, isFalse);
    },
  );

  test('restaura o papel do organizador ao reabrir', () async {
    store.saved = repository.access(RoomRole.organizer);
    await controller.restore();
    expect(controller.isOrganizer, isTrue);
    expect(controller.session, isNotNull);
    expect(repository.creates, 0);
  });

  test('encerramento remoto limpa a sessão do participante', () async {
    await controller.join('AB3K7P');
    repository.events.add({'type': 'ROOM_CLOSED', 'roomCode': 'AB3K7P'});
    await Future<void>.delayed(Duration.zero);
    expect(controller.session, isNull);
    expect(store.saved, isNull);
    expect(controller.error, contains('organizador encerrou'));
  });
}
