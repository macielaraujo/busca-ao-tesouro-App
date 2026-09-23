import 'package:flutter_test/flutter_test.dart';
import 'package:busca_ao_tesouro/game_domain.dart';

void main() {
  test('EMA suaviza leituras de RSSI', () {
    final filter = RssiFilter(alpha: .25);
    expect(filter.update(-80), -80);
    expect(filter.update(-60), -75);
  });

  test('classifica os limites de proximidade', () {
    expect(proximityFor(-90), ProximityLevel.veryFar);
    expect(proximityFor(-80), ProximityLevel.far);
    expect(proximityFor(-70), ProximityLevel.approaching);
    expect(proximityFor(-60), ProximityLevel.near);
    expect(proximityFor(-50), ProximityLevel.veryNear);
    expect(proximityFor(-49), ProximityLevel.hot);
  });

  test('interpreta o GAME_STATE enviado pelo servidor', () {
    final session = GameSession.fromJson({
      'gameId': 'game-001',
      'status': 'RUNNING',
      'activeCheckpointId': 2,
      'completed': [1],
      'total': 3,
      'clue': 'Procure a próxima pista',
      'startedAt': '2026-09-21T12:00:00.000Z',
    });

    expect(session.currentCheckpoint, 2);
    expect(session.completedCheckpoints, [1]);
    expect(session.totalCheckpoints, 3);
    expect(session.currentHint, 'Procure a próxima pista');
    expect(session.status, GameStatus.running);
  });
}
