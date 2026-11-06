import 'package:busca_ao_tesouro/game_domain.dart';
import 'package:busca_ao_tesouro/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 11, 6, 12);
  GameSession session({String status = 'RUNNING', String? finishedAt}) =>
      GameSession.fromJson({
        'gameId': 'timer-test',
        'status': status,
        'startedAt': start.toIso8601String(),
        'finishedAt': finishedAt,
        'total': 3,
      });

  test('tempo usa a data inicial e recupera intervalos sem ticks', () {
    final game = session();
    expect(game.elapsedAt(start.add(const Duration(seconds: 65))), 65);
    expect(game.elapsedAt(start.add(const Duration(hours: 2))), 7200);
    expect(game.elapsedAt(start.subtract(const Duration(seconds: 5))), 0);
  });

  test('partida finalizada mantém a duração final ao ser reaberta', () {
    final game = session(
      status: 'COMPLETED',
      finishedAt: start.add(const Duration(minutes: 5)).toIso8601String(),
    );
    expect(game.elapsedAt(start.add(const Duration(days: 10))), 300);
  });

  test(
    'ausência de data não inventa uma duração e aceita tempo do servidor',
    () {
      expect(GameSession.fromJson({}).elapsedAt(start), 0);
      expect(
        GameSession.fromJson({
          'status': 'FINISHED',
          'elapsedSeconds': 42,
        }).elapsedAt(start),
        42,
      );
    },
  );

  testWidgets('contador avança sem evento e atualiza ao retomar o aplicativo', (
    tester,
  ) async {
    var now = start;
    await tester.pumpWidget(
      MaterialApp(home: ProgressCard(session(), now: () => now)),
    );
    expect(find.text('Tempo de partida: 00:00'), findsOneWidget);
    now = start.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Tempo de partida: 00:02'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = start.add(const Duration(minutes: 10));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('Tempo de partida: 10:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
