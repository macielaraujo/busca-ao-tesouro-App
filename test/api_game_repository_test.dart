import 'package:busca_ao_tesouro/game_domain.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Dio dio;
  late List<RequestOptions> requests;

  setUp(() {
    requests = [];
    dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {
                'gameId': 'game-001',
                'status': options.path.endsWith('/start') ? 'RUNNING' : 'IDLE',
                'total': 3,
              },
            ),
          );
        },
      ),
    );
  });

  tearDown(() => dio.close(force: true));

  test(
    'autentica início e encerramento sem enviar token na consulta',
    () async {
      final repository = ApiGameRepository(dio: dio, adminToken: 'test-admin');

      final session = await repository.startGame();
      await repository.state(session.gameId);
      await repository.endGame();

      expect(session.status, GameStatus.running);
      expect(requests.map((request) => request.method), [
        'POST',
        'GET',
        'POST',
      ]);
      expect(requests.map((request) => request.path), [
        '/api/game/start',
        '/api/game',
        '/api/game/end',
      ]);
      expect(requests[0].headers['x-admin-token'], 'test-admin');
      expect(requests[1].headers.containsKey('x-admin-token'), isFalse);
      expect(requests[2].headers['x-admin-token'], 'test-admin');
    },
  );

  test('bloqueia operações administrativas sem token antes da rede', () async {
    final repository = ApiGameRepository(dio: dio, adminToken: '  ');

    await expectLater(repository.startGame(), throwsStateError);
    await expectLater(repository.endGame(), throwsStateError);
    expect(requests, isEmpty);

    final session = await repository.state('game-001');
    expect(session.gameId, 'game-001');
    expect(requests.single.headers.containsKey('x-admin-token'), isFalse);
  });
}
