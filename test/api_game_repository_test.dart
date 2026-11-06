import 'package:busca_ao_tesouro/game_domain.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Dio dio;
  late List<RequestOptions> requests;
  var errorStatus = 0;
  setUp(() {
    errorStatus = 0;
    requests = [];
    dio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          if (errorStatus != 0) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(
                  requestOptions: options,
                  statusCode: errorStatus,
                  data: {'message': 'Sala não encontrada ou encerrada.'},
                ),
              ),
            );
            return;
          }
          final game = {
            'gameId': 'game-001',
            'roomCode': 'AB3K7P',
            'status': 'RUNNING',
            'total': 3,
          };
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: options.method == 'GET'
                  ? game
                  : {
                      'roomCode': 'AB3K7P',
                      'role': options.path.endsWith('/join')
                          ? 'participant'
                          : 'organizer',
                      'accessToken': 'room-token',
                      'game': game,
                    },
            ),
          );
        },
      ),
    );
  });
  tearDown(() => dio.close(force: true));

  test(
    'cria e entra sem segredo administrativo; consulta e fim autenticam a sala',
    () async {
      final repository = ApiGameRepository(dio: dio);
      final owner = await repository.createRoom();
      final participant = await repository.joinRoom(' ab3k7p ');
      await repository.state(participant.access);
      await repository.endRoom(owner.access);
      expect(owner.access.role, RoomRole.organizer);
      expect(participant.access.role, RoomRole.participant);
      expect(requests.map((r) => r.path), [
        '/api/rooms',
        '/api/rooms/join',
        '/api/rooms/AB3K7P',
        '/api/rooms/AB3K7P/end',
      ]);
      expect(requests[1].data, {'code': 'AB3K7P'});
      expect(requests[0].headers.containsKey('Authorization'), isFalse);
      expect(requests[1].headers.containsKey('Authorization'), isFalse);
      expect(requests[2].headers['Authorization'], 'Bearer room-token');
      expect(requests[3].headers['Authorization'], 'Bearer room-token');
      expect(
        requests.every((r) => !r.headers.containsKey('x-admin-token')),
        isTrue,
      );
    },
  );

  test('resposta de sala encerrada preserva a mensagem do servidor', () async {
    errorStatus = 404;
    await expectLater(
      ApiGameRepository(dio: dio).joinRoom('AB3K7P'),
      throwsA(
        isA<RoomUnavailable>().having(
          (e) => e.message,
          'message',
          contains('encerrada'),
        ),
      ),
    );
  });
}
